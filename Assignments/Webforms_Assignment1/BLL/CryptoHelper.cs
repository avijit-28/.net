using System;
using System.Configuration;
using System.IO;
using System.Security.Cryptography;
using System.Text;

namespace Webforms_Assignment1.BLL
{
    public static class CryptoHelper
    {
        private const string AppSettingsKeyName = "MfaEncryptionKey";
        private const string FallbackDevKey = "VaultPulse-Dev-Mfa-Aes256-Key-ChangeInProd!";

        private static byte[] GetAes256Key()
        {
            string configuredKey = ConfigurationManager.AppSettings[AppSettingsKeyName];
            string keyMaterial = string.IsNullOrWhiteSpace(configuredKey) ? FallbackDevKey : configuredKey;

            using (var sha256 = SHA256.Create())
            {
                return sha256.ComputeHash(Encoding.UTF8.GetBytes(keyMaterial));
            }
        }

        /// <summary>
        /// Encrypts plaintext using AES-256-CBC with a random 16-byte IV prepended to the ciphertext.
        /// Returns a Base64-encoded payload.
        /// </summary>
        public static string Encrypt(string plaintext)
        {
            if (string.IsNullOrEmpty(plaintext))
            {
                throw new ArgumentException("Plaintext cannot be null or empty.", nameof(plaintext));
            }

            byte[] key = GetAes256Key();

            using (var aes = Aes.Create())
            {
                aes.KeySize = 256;
                aes.BlockSize = 128;
                aes.Mode = CipherMode.CBC;
                aes.Padding = PaddingMode.PKCS7;
                aes.Key = key;
                aes.GenerateIV();

                byte[] iv = aes.IV;
                byte[] plainBytes = Encoding.UTF8.GetBytes(plaintext);

                using (var ms = new MemoryStream())
                {
                    ms.Write(iv, 0, iv.Length);
                    using (var cs = new CryptoStream(ms, aes.CreateEncryptor(), CryptoStreamMode.Write))
                    {
                        cs.Write(plainBytes, 0, plainBytes.Length);
                        cs.FlushFinalBlock();
                    }
                    return Convert.ToBase64String(ms.ToArray());
                }
            }
        }

        /// <summary>
        /// Decrypts a Base64-encoded AES-256-CBC payload produced by Encrypt().
        /// </summary>
        public static string Decrypt(string encryptedBase64)
        {
            if (string.IsNullOrWhiteSpace(encryptedBase64))
            {
                throw new ArgumentException("Encrypted payload cannot be null or whitespace.", nameof(encryptedBase64));
            }

            byte[] payload = Convert.FromBase64String(encryptedBase64);
            if (payload.Length <= 16)
            {
                throw new CryptographicException("Invalid encrypted payload length.");
            }

            byte[] key = GetAes256Key();
            byte[] iv = new byte[16];
            Buffer.BlockCopy(payload, 0, iv, 0, 16);

            int cipherLength = payload.Length - 16;
            byte[] cipherBytes = new byte[cipherLength];
            Buffer.BlockCopy(payload, 16, cipherBytes, 0, cipherLength);

            using (var aes = Aes.Create())
            {
                aes.KeySize = 256;
                aes.BlockSize = 128;
                aes.Mode = CipherMode.CBC;
                aes.Padding = PaddingMode.PKCS7;
                aes.Key = key;
                aes.IV = iv;

                using (var ms = new MemoryStream())
                {
                    using (var cs = new CryptoStream(ms, aes.CreateDecryptor(), CryptoStreamMode.Write))
                    {
                        cs.Write(cipherBytes, 0, cipherBytes.Length);
                        cs.FlushFinalBlock();
                    }
                    return Encoding.UTF8.GetString(ms.ToArray());
                }
            }
        }
    }
}
