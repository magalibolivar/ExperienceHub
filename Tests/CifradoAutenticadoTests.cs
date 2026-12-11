using System;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace Tests
{
    /// <summary>
    /// DNI con cifrado autenticado: AES-128-CBC + HMAC-SHA256 (encrypt-then-MAC), formato
    /// Base64(IV + CipherText + Tag). Ida y vuelta, tag alterado rechazado y lectura del formato viejo.
    /// </summary>
    [TestClass]
    public class CifradoAutenticadoTests
    {
        // MSTest v1 (QualityTools) no trae Assert.ThrowsException.
        private static T Lanza<T>(System.Action accion, string mensaje = null) where T : System.Exception
        {
            try { accion(); }
            catch (T ex) { return ex; }
            catch (System.Exception ex) { Assert.Fail("Se esperaba " + typeof(T).Name + " y se lanzó " + ex.GetType().Name + ". " + mensaje); }
            Assert.Fail("Se esperaba " + typeof(T).Name + ". " + mensaje);
            return null;
        }

        private static byte[] ClaveFija()
        {
            var k = new byte[16];
            for (int i = 0; i < k.Length; i++) k[i] = (byte)(i * 7 + 3);
            return k;
        }

        [TestMethod]
        public void Encriptador_IdaYVuelta_FormatoNuevo()
        {
            string cifrado = Seguridad.Encriptador.Encriptar("30123456");
            byte[] datos = Convert.FromBase64String(cifrado);

            // IV (16) + 1 bloque (16) + tag (32) = 64 bytes para un DNI de 8 dígitos.
            Assert.AreEqual(64, datos.Length, "El formato nuevo es IV + CipherText + Tag.");
            Assert.IsTrue(Seguridad.Encriptador.EsFormatoAutenticado(cifrado));
            Assert.AreEqual("30123456", Seguridad.Encriptador.Desencriptar(cifrado));
        }

        [TestMethod]
        public void Encriptador_MismoTexto_CifradosDistintos_PorIvAleatorio()
        {
            Assert.AreNotEqual(Seguridad.Encriptador.Encriptar("30123456"), Seguridad.Encriptador.Encriptar("30123456"));
        }

        [TestMethod]
        public void CifradoAutenticado_IdaYVuelta_ConClaveFija()
        {
            var clave = ClaveFija();
            byte[] plano = Encoding.UTF8.GetBytes("DNI 12.345.678 – ñ");
            byte[] cifrado = Seguridad.CifradoAutenticado.Cifrar(plano, clave);
            CollectionAssert.AreEqual(plano, Seguridad.CifradoAutenticado.Descifrar(cifrado, clave));
        }

        [TestMethod]
        public void TagAlterado_EsRechazado()
        {
            var clave = ClaveFija();
            byte[] cifrado = Seguridad.CifradoAutenticado.Cifrar(Encoding.UTF8.GetBytes("30123456"), clave);
            cifrado[cifrado.Length - 1] ^= 0x01;   // un bit del tag
            Lanza<CryptographicException>(() => Seguridad.CifradoAutenticado.Descifrar(cifrado, clave));
        }

        [TestMethod]
        public void CipherTextAlterado_EsRechazado_AntesDeDescifrar()
        {
            var clave = ClaveFija();
            byte[] cifrado = Seguridad.CifradoAutenticado.Cifrar(Encoding.UTF8.GetBytes("30123456"), clave);
            cifrado[20] ^= 0x80;                   // un bit del texto cifrado (el tag ya no coincide)
            Lanza<CryptographicException>(() => Seguridad.CifradoAutenticado.Descifrar(cifrado, clave));

            byte[] ivAlterado = Seguridad.CifradoAutenticado.Cifrar(Encoding.UTF8.GetBytes("30123456"), clave);
            ivAlterado[0] ^= 0x01;                 // un bit del IV
            Lanza<CryptographicException>(() => Seguridad.CifradoAutenticado.Descifrar(ivAlterado, clave));
        }

        [TestMethod]
        public void Encriptador_TagAlterado_NoDevuelveElTextoPlano()
        {
            byte[] datos = Convert.FromBase64String(Seguridad.Encriptador.Encriptar("30123456"));
            datos[datos.Length - 5] ^= 0x10;
            string alterado = Convert.ToBase64String(datos);

            Lanza<CryptographicException>(() => Seguridad.Encriptador.Desencriptar(alterado));
            Assert.AreNotEqual("30123456", Seguridad.Encriptador.TryDesencriptar(alterado),
                "Un valor manipulado nunca debe leerse como el DNI original.");
        }

        [TestMethod]
        public void FormatoViejo_SinTag_SigueLegible()
        {
            // Formato anterior: Base64(IV + CipherText), sin tag, cifrado con la MISMA clave maestra.
            var clave = ClaveFija();
            byte[] viejo = Seguridad.CifradoAutenticado.CifrarFormatoAnterior(Encoding.UTF8.GetBytes("27999888"), clave);
            Assert.AreEqual(32, viejo.Length);
            Assert.IsFalse(Seguridad.CifradoAutenticado.EsFormatoActual(Convert.ToBase64String(viejo)));
            Assert.AreEqual("27999888", Encoding.UTF8.GetString(Seguridad.CifradoAutenticado.Descifrar(viejo, clave)));
        }

        [TestMethod]
        public void Encriptador_LeeFormatoViejo_ConLaClaveDelAmbiente()
        {
            // El Encriptador usa su clave cargada (key.dat del ambiente); se obtiene por reflexión para
            // fabricar un valor del formato viejo como los que hay guardados en la base.
            var campo = typeof(Seguridad.Encriptador).GetField("_claveAES",
                System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Static);
            Assert.IsNotNull(campo, "No se encontró la clave del Encriptador.");
            Seguridad.Encriptador.Encriptar("x");   // fuerza la carga de la clave
            var clave = (byte[])campo.GetValue(null);

            string viejo = Convert.ToBase64String(
                Seguridad.CifradoAutenticado.CifrarFormatoAnterior(Encoding.UTF8.GetBytes("27999888"), clave));
            Assert.IsFalse(Seguridad.Encriptador.EsFormatoAutenticado(viejo));
            Assert.AreEqual("27999888", Seguridad.Encriptador.Desencriptar(viejo));
            Assert.AreEqual("27999888", Seguridad.Encriptador.TryDesencriptar(viejo));
        }

        [TestMethod]
        public void ClaveMac_EsDistintaDeLaClaveAes()
        {
            var clave = ClaveFija();
            byte[] mac = Seguridad.CifradoAutenticado.DerivarClaveMac(clave);
            Assert.AreEqual(32, mac.Length);
            Assert.IsFalse(mac.Take(clave.Length).SequenceEqual(clave), "La subclave HMAC no debe ser la de AES.");
            CollectionAssert.AreEqual(mac, Seguridad.CifradoAutenticado.DerivarClaveMac(clave), "La derivación es determinística.");
        }

        [TestMethod]
        public void LargoInvalido_EsRechazado()
        {
            var clave = ClaveFija();
            Lanza<CryptographicException>(() => Seguridad.CifradoAutenticado.Descifrar(new byte[48], clave));
            Lanza<CryptographicException>(() => Seguridad.CifradoAutenticado.Descifrar(new byte[70], clave));
        }
    }
}
