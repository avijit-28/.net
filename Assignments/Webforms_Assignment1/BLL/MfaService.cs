using System;
using System.Collections.Generic;
using System.Security.Cryptography;
using System.Text;
using OtpNet;
using QRCoder;
using Webforms_Assignment1.DAL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1.BLL
{
    public class MfaService
    {
        public const int MaxMfaAttempts = 5;
        public const int MfaLockoutMinutes = 10;
        public const int EnrollmentExpiryMinutes = 10;

        private readonly MfaDAL _mfaDal = new MfaDAL();

        public MfaState GetMfaState(int userId)
        {
            return _mfaDal.GetUserMfaState(userId);
        }

        public EnrollmentChallengeResult BeginEnrollment(int userId, string username, string issuer = "VaultPulse")
        {
            if (userId <= 0 || string.IsNullOrWhiteSpace(username))
            {
                return new EnrollmentChallengeResult
                {
                    Success = false,
                    Message = "Valid user information is required to begin MFA enrollment."
                };
            }

            byte[] secretBytes = KeyGeneration.GenerateRandomKey(20);
            string base32Secret = Base32Encoding.ToString(secretBytes);
            string encryptedSecret = CryptoHelper.Encrypt(base32Secret);

            Guid challengeId = Guid.NewGuid();
            DateTime expiresAtUtc = DateTime.UtcNow.AddMinutes(EnrollmentExpiryMinutes);

            _mfaDal.BeginMfaEnrollment(userId, challengeId, encryptedSecret, expiresAtUtc);

            string safeIssuer = Uri.EscapeDataString(string.IsNullOrWhiteSpace(issuer) ? "VaultPulse" : issuer.Trim());
            string safeAccount = Uri.EscapeDataString(username.Trim());
            string otpAuthUri = string.Format(
                "otpauth://totp/{0}:{1}?secret={2}&issuer={0}&algorithm=SHA1&digits=6&period=30",
                safeIssuer,
                safeAccount,
                base32Secret);

            byte[] qrPngBytes = GenerateQrPng(otpAuthUri);

            return new EnrollmentChallengeResult
            {
                Success = true,
                Message = "Scan the QR code with your authenticator app and enter the 6-digit verification code.",
                ChallengeId = challengeId,
                ManualEntryKey = base32Secret,
                OtpAuthUri = otpAuthUri,
                QrCodePngBytes = qrPngBytes,
                QrCodeBase64 = Convert.ToBase64String(qrPngBytes),
                ExpiresAtUtc = expiresAtUtc
            };
        }

        public MfaVerifyResult ConfirmEnrollment(int userId, Guid challengeId, string totpCode)
        {
            string normalizedCode = NormalizeTotpCode(totpCode);
            if (normalizedCode.Length != 6)
            {
                return new MfaVerifyResult { Success = false, Message = "Enter a valid 6-digit verification code." };
            }

            MfaState state = _mfaDal.GetUserMfaState(userId);
            if (state == null ||
                !state.PendingChallengeId.HasValue ||
                state.PendingChallengeId.Value != challengeId ||
                string.IsNullOrWhiteSpace(state.PendingSecretEncrypted))
            {
                return new MfaVerifyResult { Success = false, Message = "Enrollment challenge is invalid or expired. Please start again." };
            }

            string base32Secret = CryptoHelper.Decrypt(state.PendingSecretEncrypted);
            byte[] secretBytes = Base32Encoding.ToBytes(base32Secret);
            var totp = new Totp(secretBytes, step: 30, mode: OtpHashMode.Sha1, totpSize: 6);

            long matchedStep;
            bool isValid = totp.VerifyTotp(normalizedCode, out matchedStep, new VerificationWindow(previous: 1, future: 1));
            if (!isValid)
            {
                return new MfaVerifyResult { Success = false, Message = "Invalid verification code. Please check your authenticator app time and try again." };
            }

            AuthResult confirmResult = _mfaDal.ConfirmMfaEnrollment(userId, challengeId, matchedStep);
            if (!confirmResult.Success)
            {
                return new MfaVerifyResult { Success = false, Message = confirmResult.Message };
            }

            List<string> recoveryCodes = GenerateRecoveryCodes(userId);

            return new MfaVerifyResult
            {
                Success = true,
                Message = "MFA enabled successfully. Save these one-time recovery codes in a secure place.",
                RecoveryCodes = recoveryCodes
            };
        }

        public MfaVerifyResult VerifyLoginCode(int userId, string totpCode)
        {
            MfaState state = _mfaDal.GetUserMfaState(userId);
            if (state == null || !state.IsEnabled || string.IsNullOrWhiteSpace(state.SecretEncrypted))
            {
                return new MfaVerifyResult { Success = false, Message = "MFA is not enabled for this account." };
            }

            if (state.LockedUntilUtc.HasValue && state.LockedUntilUtc.Value > DateTime.UtcNow)
            {
                return new MfaVerifyResult
                {
                    Success = false,
                    IsLockedOut = true,
                    LockedUntilUtc = state.LockedUntilUtc,
                    Message = "MFA verification is temporarily locked due to too many failed attempts."
                };
            }

            string normalizedCode = NormalizeTotpCode(totpCode);
            if (normalizedCode.Length != 6)
            {
                _mfaDal.RecordMfaFailure(userId, MaxMfaAttempts, MfaLockoutMinutes);
                return new MfaVerifyResult { Success = false, Message = "Invalid 6-digit verification code." };
            }

            string base32Secret = CryptoHelper.Decrypt(state.SecretEncrypted);
            byte[] secretBytes = Base32Encoding.ToBytes(base32Secret);
            var totp = new Totp(secretBytes, step: 30, mode: OtpHashMode.Sha1, totpSize: 6);

            long matchedStep;
            bool isValid = totp.VerifyTotp(normalizedCode, out matchedStep, new VerificationWindow(previous: 1, future: 1));

            // Replay protection: reject any time step <= LastAcceptedTimeStep
            if (!isValid || matchedStep <= state.LastAcceptedTimeStep)
            {
                _mfaDal.RecordMfaFailure(userId, MaxMfaAttempts, MfaLockoutMinutes);
                bool nowLocked = state.FailedAttemptCount + 1 >= MaxMfaAttempts;
                return new MfaVerifyResult
                {
                    Success = false,
                    IsLockedOut = nowLocked,
                    Message = nowLocked
                        ? "Too many failed MFA attempts. Verification is temporarily locked."
                        : "Invalid or already-used verification code."
                };
            }

            _mfaDal.UpdateMfaTimeStep(userId, matchedStep);
            return new MfaVerifyResult
            {
                Success = true,
                Message = "MFA verification successful."
            };
        }

        public List<string> GenerateRecoveryCodes(int userId, int count = 8)
        {
            const string alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
            var plainCodes = new List<string>(count);
            var hashedCodes = new List<string>(count);
            byte[] buffer = new byte[8];

            using (var rng = RandomNumberGenerator.Create())
            {
                for (int i = 0; i < count; i++)
                {
                    rng.GetBytes(buffer);
                    var sb = new StringBuilder(9);
                    for (int j = 0; j < 8; j++)
                    {
                        if (j == 4)
                        {
                            sb.Append('-');
                        }
                        sb.Append(alphabet[buffer[j] % alphabet.Length]);
                    }

                    string code = sb.ToString();
                    plainCodes.Add(code);
                    hashedCodes.Add(PasswordHasher.HashToken(code));
                }
            }

            _mfaDal.SaveRecoveryCodes(userId, hashedCodes);
            return plainCodes;
        }

        public MfaVerifyResult ConsumeRecoveryCode(int userId, string recoveryCode)
        {
            MfaState state = _mfaDal.GetUserMfaState(userId);
            if (state == null || !state.IsEnabled)
            {
                return new MfaVerifyResult { Success = false, Message = "MFA is not enabled for this account." };
            }

            if (state.LockedUntilUtc.HasValue && state.LockedUntilUtc.Value > DateTime.UtcNow)
            {
                return new MfaVerifyResult
                {
                    Success = false,
                    IsLockedOut = true,
                    LockedUntilUtc = state.LockedUntilUtc,
                    Message = "MFA verification is temporarily locked due to too many failed attempts."
                };
            }

            if (string.IsNullOrWhiteSpace(recoveryCode))
            {
                _mfaDal.RecordMfaFailure(userId, MaxMfaAttempts, MfaLockoutMinutes);
                return new MfaVerifyResult { Success = false, Message = "Invalid recovery code." };
            }

            string normalized = recoveryCode.Trim().ToUpperInvariant();
            string codeHash = PasswordHasher.HashToken(normalized);

            bool consumed = _mfaDal.ConsumeRecoveryCode(userId, codeHash);
            if (!consumed)
            {
                _mfaDal.RecordMfaFailure(userId, MaxMfaAttempts, MfaLockoutMinutes);
                return new MfaVerifyResult { Success = false, Message = "Invalid or already-used recovery code." };
            }

            return new MfaVerifyResult
            {
                Success = true,
                Message = "Recovery code accepted."
            };
        }

        public AuthResult DisableMfa(int targetUserId, int actorUserId)
        {
            return _mfaDal.DisableMfa(targetUserId, actorUserId);
        }

        private static byte[] GenerateQrPng(string otpAuthUri)
        {
            using (var qrGenerator = new QRCodeGenerator())
            using (var qrData = qrGenerator.CreateQrCode(otpAuthUri, QRCodeGenerator.ECCLevel.Q))
            using (var pngQr = new PngByteQRCode(qrData))
            {
                return pngQr.GetGraphic(8);
            }
        }

        private static string NormalizeTotpCode(string code)
        {
            if (string.IsNullOrWhiteSpace(code))
            {
                return string.Empty;
            }

            var sb = new StringBuilder(6);
            foreach (char c in code)
            {
                if (char.IsDigit(c))
                {
                    sb.Append(c);
                }
            }
            return sb.ToString();
        }
    }
}
