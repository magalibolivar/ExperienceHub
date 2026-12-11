using System;
using System.Security.Cryptography;
using System.Text;

namespace Seguridad
{
    /// <summary>
    /// Cifrado AUTENTICADO de datos sensibles (DNI): AES-128-CBC + HMAC-SHA256 en modo
    /// encrypt-then-MAC. Funciones PURAS con la clave maestra explícita: no cargan ni crean key.dat
    /// (eso lo hace <see cref="Encriptador"/>), por eso las pueden usar el diagnóstico de cifrado y
    /// las pruebas sin efectos secundarios.
    /// </summary>
    internal static class CifradoAutenticado
    {
        //   Formato actual:   Base64( IV[16] + CipherText[16·n] + Tag[32] ),
        //                     Tag = HMAC-SHA256(claveMac, IV + CipherText).
        //   Formato anterior: Base64( IV[16] + CipherText[16] ) — sin tag. Solo se cifraban DNI
        //                     (≤ 15 bytes → un único bloque), así que todo valor viejo mide 32 bytes.
        //   Claves: la de AES es la de key.dat (la misma de siempre, para poder leer el formato
        //   anterior); la de HMAC es una SUBCLAVE derivada de ella (HMAC-SHA256 con una etiqueta
        //   fija), distinta de la de AES. Al descifrar se verifica el tag ANTES de descifrar.
        //   El formato se distingue por el LARGO (32 = anterior, ≥ 64 = actual), nunca "probando":
        //   así un valor actual con el tag alterado se rechaza siempre, sin caer al formato viejo.
        internal const int LargoIv = 16, LargoBloque = 16, LargoTag = 32;
        internal const int LargoFormatoAnterior = LargoIv + LargoBloque;               // 32
        internal const int LargoMinimoActual    = LargoIv + LargoBloque + LargoTag;    // 64
        private static readonly byte[] EtiquetaClaveMac = Encoding.UTF8.GetBytes("ExperienceHub/DNI/HMAC-SHA256/v2");

        /// <summary>Subclave de HMAC derivada de la clave maestra (key.dat): HMAC-SHA256(maestra, etiqueta).
        /// 32 bytes, distinta de la clave de AES.</summary>
        internal static byte[] DerivarClaveMac(byte[] claveMaestra)
        {
            if (claveMaestra == null) throw new ArgumentNullException(nameof(claveMaestra));
            using (var h = new HMACSHA256(claveMaestra)) return h.ComputeHash(EtiquetaClaveMac);
        }


        /// <summary>IV + AES-CBC(texto) + HMAC-SHA256(IV + cipher) con la clave maestra dada.</summary>
        internal static byte[] Cifrar(byte[] textoPlano, byte[] claveMaestra)
        {
            byte[] iv, cifrado;
            using (var aes = CrearAes(claveMaestra))
            {
                aes.GenerateIV();
                iv = aes.IV;
                using (var enc = aes.CreateEncryptor())
                    cifrado = enc.TransformFinalBlock(textoPlano, 0, textoPlano.Length);
            }
            byte[] tag = CalcularTag(DerivarClaveMac(claveMaestra), iv, cifrado, 0, cifrado.Length);

            byte[] resultado = new byte[iv.Length + cifrado.Length + tag.Length];
            Buffer.BlockCopy(iv,      0, resultado, 0,                         iv.Length);
            Buffer.BlockCopy(cifrado, 0, resultado, iv.Length,                 cifrado.Length);
            Buffer.BlockCopy(tag,     0, resultado, iv.Length + cifrado.Length, tag.Length);
            return resultado;
        }

        /// <summary>Formato ANTERIOR (sin tag): IV + AES-CBC(texto). Solo para compatibilidad y pruebas.</summary>
        internal static byte[] CifrarFormatoAnterior(byte[] textoPlano, byte[] claveMaestra)
        {
            using (var aes = CrearAes(claveMaestra))
            {
                aes.GenerateIV();
                using (var enc = aes.CreateEncryptor())
                {
                    byte[] cifrado = enc.TransformFinalBlock(textoPlano, 0, textoPlano.Length);
                    byte[] r = new byte[LargoIv + cifrado.Length];
                    Buffer.BlockCopy(aes.IV, 0, r, 0, LargoIv);
                    Buffer.BlockCopy(cifrado, 0, r, LargoIv, cifrado.Length);
                    return r;
                }
            }
        }

        /// <summary>
        /// Descifra un blob con la clave maestra dada. 32 bytes → formato anterior (sin tag).
        /// ≥ 64 bytes con forma IV + n·bloque + tag → verifica el tag y recién entonces descifra.
        /// Cualquier otra forma, o tag inválido → CryptographicException.
        /// </summary>
        internal static byte[] Descifrar(byte[] datos, byte[] claveMaestra)
        {
            if (datos == null) throw new ArgumentNullException(nameof(datos));

            if (datos.Length == LargoFormatoAnterior)
                return DescifrarAes(datos, LargoIv, datos.Length - LargoIv, claveMaestra);

            int largoCifrado = datos.Length - LargoIv - LargoTag;
            if (datos.Length < LargoMinimoActual || largoCifrado % LargoBloque != 0)
                throw new CryptographicException("El valor no tiene la forma de un dato cifrado (IV + bloques + tag).");

            byte[] esperado = CalcularTag(DerivarClaveMac(claveMaestra), datos, datos, LargoIv, largoCifrado);
            if (!IgualesEnTiempoConstante(esperado, datos, LargoIv + largoCifrado))
                throw new CryptographicException("Tag de autenticación inválido: el dato cifrado fue alterado o la clave no corresponde.");

            return DescifrarAes(datos, LargoIv, largoCifrado, claveMaestra);
        }

        private static Aes CrearAes(byte[] claveMaestra)
        {
            var aes = Aes.Create();
            aes.KeySize = 128;
            aes.Mode    = CipherMode.CBC;
            aes.Padding = PaddingMode.PKCS7;
            aes.Key     = claveMaestra;
            return aes;
        }

        private static byte[] DescifrarAes(byte[] datos, int inicio, int largo, byte[] claveMaestra)
        {
            using (var aes = CrearAes(claveMaestra))
            {
                var iv = new byte[LargoIv];
                Buffer.BlockCopy(datos, 0, iv, 0, LargoIv);
                aes.IV = iv;
                using (var dec = aes.CreateDecryptor())
                    return dec.TransformFinalBlock(datos, inicio, largo);
            }
        }

        // Tag = HMAC-SHA256(claveMac, IV + CipherText). El IV son los primeros 16 bytes de 'iv'
        // (el arreglo del IV o el blob completo); el cifrado, 'largo' bytes de 'cifrado' desde 'inicio'.
        private static byte[] CalcularTag(byte[] claveMac, byte[] iv, byte[] cifrado, int inicio, int largo)
        {
            using (var h = new HMACSHA256(claveMac))
            {
                h.TransformBlock(iv, 0, LargoIv, null, 0);
                h.TransformFinalBlock(cifrado, inicio, largo);
                return h.Hash;
            }
        }

        // Compara el tag esperado con el que trae el dato (desde 'desde') sin cortar en la primera diferencia.
        private static bool IgualesEnTiempoConstante(byte[] esperado, byte[] datos, int desde)
        {
            if (datos.Length - desde != esperado.Length) return false;
            int diff = 0;
            for (int i = 0; i < esperado.Length; i++) diff |= esperado[i] ^ datos[desde + i];
            return diff == 0;
        }

        /// <summary>True si el valor (Base64) tiene la forma del formato actual: IV + n bloques + tag.</summary>
        internal static bool EsFormatoActual(string valor)
        {
            if (string.IsNullOrEmpty(valor)) return false;
            try
            {
                byte[] d = Convert.FromBase64String(valor);
                return d.Length >= LargoMinimoActual && (d.Length - LargoIv - LargoTag) % LargoBloque == 0;
            }
            catch (FormatException) { return false; }
        }
    }
}
