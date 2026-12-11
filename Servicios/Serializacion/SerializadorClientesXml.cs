using System;
using System.IO;
using System.Runtime.Serialization;
using System.Text;
using System.Xml;

namespace Servicios.Serializacion
{
    /// <summary>
    /// A03 — Exportación de la lista de clientes a XML con <see cref="DataContractSerializer"/>
    /// (mismo enfoque que <see cref="SerializadorInformes"/>: legible, estable, sin BinaryFormatter).
    /// Serializa <see cref="BE.ExportacionClientes"/>, que ya trae el DNI ENMASCARADO: este
    /// serializador nunca recibe ni escribe un DNI en claro. Los archivos van a
    /// %LOCALAPPDATA%\ExperienceHub\Exportaciones\Clientes_yyyyMMdd_HHmmss.xml.
    /// </summary>
    public static class SerializadorClientesXml
    {
        private static readonly DataContractSerializer _serializer =
            new DataContractSerializer(typeof(BE.ExportacionClientes));

        /// <summary>Carpeta portable de exportaciones (se crea si no existe).</summary>
        public static string CarpetaExportaciones()
        {
            string dir = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "ExperienceHub", "Exportaciones");
            Directory.CreateDirectory(dir);
            return dir;
        }

        /// <summary>Nombre del archivo para un momento dado: Clientes_yyyyMMdd_HHmmss.xml.</summary>
        public static string NombreArchivo(DateTime momento) => "Clientes_" + momento.ToString("yyyyMMdd_HHmmss") + ".xml";

        /// <summary>Serializa la exportación a una cadena XML con sangría.</summary>
        public static string Serializar(BE.ExportacionClientes exportacion)
        {
            if (exportacion == null) throw new ArgumentNullException(nameof(exportacion));
            var sb = new StringBuilder();
            var settings = new XmlWriterSettings { Indent = true, Encoding = Encoding.UTF8 };
            using (var w = XmlWriter.Create(sb, settings))
                _serializer.WriteObject(w, exportacion);
            return sb.ToString();
        }

        /// <summary>Reconstruye la exportación desde XML (ida y vuelta; lo usan las pruebas y quien
        /// quiera volver a leer un archivo exportado).</summary>
        public static BE.ExportacionClientes Deserializar(string xml)
        {
            if (string.IsNullOrWhiteSpace(xml))
                throw new BE.AppException("err.exportxml.vacio", "El archivo de exportación está vacío o no es válido.");
            try
            {
                using (var r = XmlReader.Create(new StringReader(xml)))
                    return (BE.ExportacionClientes)_serializer.ReadObject(r);
            }
            catch (Exception ex) when (ex is SerializationException || ex is XmlException || ex is InvalidCastException)
            {
                throw new BE.AppException("err.exportxml.corrupto",
                    "No se pudo leer la exportación de clientes: el archivo está dañado o es de una versión incompatible.");
            }
        }

        /// <summary>Guarda la exportación en <see cref="CarpetaExportaciones"/> y devuelve la ruta.</summary>
        public static string Guardar(BE.ExportacionClientes exportacion) => Guardar(exportacion, CarpetaExportaciones());

        /// <summary>Guarda la exportación en la carpeta indicada (Clientes_yyyyMMdd_HHmmss.xml, con el
        /// momento de <see cref="BE.ExportacionClientes.Generado"/>) y devuelve la ruta.</summary>
        public static string Guardar(BE.ExportacionClientes exportacion, string carpeta)
        {
            if (exportacion == null) throw new ArgumentNullException(nameof(exportacion));
            if (string.IsNullOrWhiteSpace(carpeta)) throw new ArgumentNullException(nameof(carpeta));
            Directory.CreateDirectory(carpeta);
            string ruta = Path.Combine(carpeta, NombreArchivo(exportacion.Generado));
            File.WriteAllText(ruta, Serializar(exportacion), new UTF8Encoding(false));
            return ruta;
        }
    }
}
