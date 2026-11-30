using System;
using System.Security.Cryptography;
using System.Text;

namespace Webforms_Assignment1.BLL
{
    public static class PasswordHasher
    {
        public const int SaltSizeBytes = 16;
        public const int HashSizeBytes = 32;
        public const int Iterations = 100000;

        /// <summary>
        /// Generates a 16-byte random salt and derives a 32-byte PBKDF2-HMAC-SHA256 hash (100,000 iterations).
        /// </summary>
        public static void HashPassword(string password, out string hashBase64, out string saltBase64)
        {
            if (string.IsNullOrEmpty(password))
            {
                throw new ArgumentException("Password cannot be null or empty.", nameof(password));
            }

            byte[] salt = new byte[SaltSizeBytes];
            using (var rng = RandomNumberGenerator.Create())
            {
                rng.GetBytes(salt);
            }

            byte[] hash;
            using (var pbkdf2 = new Rfc2898DeriveBytes(password, salt, Iterations, HashAlgorithmName.SHA256))
            {
                hash = pbkdf2.GetBytes(HashSizeBytes);
            }

            saltBase64 = Convert.ToBase64String(salt);
            hashBase64 = Convert.ToBase64String(hash);
        }

        /// <summary>
        /// Verifies a plaintext password against a stored Base64 PBKDF2-HMAC-SHA256 hash and salt using constant-time comparison.
        /// </summary>
        public static bool VerifyPassword(string password, string storedHashBase64, string storedSaltBase64)
        {
            if (string.IsNullOrEmpty(password) ||
                string.IsNullOrWhiteSpace(storedHashBase64) ||
                string.IsNullOrWhiteSpace(storedSaltBase64))
            {
                return false;
            }

            byte[] salt;
            byte[] expectedHash;
            try
            {
                salt = Convert.FromBase64String(storedSaltBase64);
                expectedHash = Convert.FromBase64String(storedHashBase64);
            }
            catch (FormatException)
            {
                return false;
            }

            if (salt.Length != SaltSizeBytes || expectedHash.Length != HashSizeBytes)
            {
                return false;
            }

            byte[] actualHash;
            using (var pbkdf2 = new Rfc2898DeriveBytes(password, salt, Iterations, HashAlgorithmName.SHA256))
            {
                actualHash = pbkdf2.GetBytes(HashSizeBytes);
            }

            return FixedTimeEquals(actualHash, expectedHash);
        }

        /// <summary>
        /// Computes a SHA-256 Base64 digest for high-entropy tokens (e.g. MFA recovery codes).
        /// </summary>
        public static string HashToken(string token)
        {
            if (string.IsNullOrWhiteSpace(token))
            {
                throw new ArgumentException("Token cannot be null or whitespace.", nameof(token));
            }

            using (var sha256 = SHA256.Create())
            {
                byte[] bytes = Encoding.UTF8.GetBytes(token.Trim().ToUpperInvariant());
                byte[] hash = sha256.ComputeHash(bytes);
                return Convert.ToBase64String(hash);
            }
        }

        /// <summary>
        /// Constant-time byte array comparison to prevent timing side-channel attacks.
        /// </summary>
        public static bool FixedTimeEquals(byte[] a, byte[] b)
        {
            if (a == null || b == null || a.Length != b.Length)
            {
                return false;
            }

            int diff = 0;
            for (int i = 0; i < a.Length; i++)
            {
                diff |= a[i] ^ b[i];
            }

            return diff == 0;
        }
    }
}
