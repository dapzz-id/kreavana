<?php

namespace App\Services;

use Illuminate\Support\Facades\Crypt;
use InvalidArgumentException;

class TotpService
{
    private const BASE32_ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
    private const RECOVERY_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    public const PERIOD_SECONDS = 30;
    public const DIGITS = 6;

    /**
     * Generate a 160-bit (20-byte) CSPRNG secret encoded as 32-char RFC 4648 Base32.
     * Recommended by RFC 4226 §4 and compatible with Microsoft Authenticator,
     * Google Authenticator, Authy, 1Password, Bitwarden, and Apple Passwords.
     */
    public function generateSecret(int $bytes = 20): string
    {
        if ($bytes < 16 || $bytes > 64) {
            throw new InvalidArgumentException('TOTP secret byte length must be between 16 and 64.');
        }

        $random = random_bytes($bytes);
        $buffer = 0;
        $bitsLeft = 0;
        $output = '';

        for ($i = 0, $len = strlen($random); $i < $len; $i++) {
            $buffer = ($buffer << 8) | ord($random[$i]);
            $bitsLeft += 8;
            while ($bitsLeft >= 5) {
                $bitsLeft -= 5;
                $index = ($buffer >> $bitsLeft) & 0x1F;
                $output .= self::BASE32_ALPHABET[$index];
            }
        }

        if ($bitsLeft > 0) {
            $index = ($buffer << (5 - $bitsLeft)) & 0x1F;
            $output .= self::BASE32_ALPHABET[$index];
        }

        return $output;
    }

    /**
     * Group Base32 secret into 4-character blocks for easy manual text entry.
     */
    public function formatSecretForDisplay(string $secret): string
    {
        $clean = strtoupper((string) preg_replace('/[^A-Za-z2-7]/', '', $secret));
        return trim(chunk_split($clean, 4, ' '));
    }

    /**
     * Build standard otpauth:// URI compatible with Microsoft Authenticator & Google Authenticator.
     */
    public function buildOtpAuthUri(string $secret, string $accountName, string $issuer = 'Kreavana'): string
    {
        $cleanIssuer = trim(str_replace(':', '', $issuer)) ?: 'Kreavana';
        $cleanAccount = trim(str_replace(':', '', $accountName)) ?: 'user';
        $cleanSecret = strtoupper((string) preg_replace('/[^A-Za-z2-7]/', '', $secret));

        $label = rawurlencode($cleanIssuer) . ':' . rawurlencode($cleanAccount);
        $query = http_build_query([
            'secret' => $cleanSecret,
            'issuer' => $cleanIssuer,
            'algorithm' => 'SHA1',
            'digits' => self::DIGITS,
            'period' => self::PERIOD_SECONDS,
        ], '', '&', PHP_QUERY_RFC3986);

        return "otpauth://totp/{$label}?{$query}";
    }

    /**
     * Compute 6-digit RFC 4226 / RFC 6238 code for a specific 30-second time slice.
     */
    public function generateCodeAtSlice(string $base32Secret, int $slice): string
    {
        $key = $this->base32Decode($base32Secret);
        $high = ($slice >> 32) & 0xFFFFFFFF;
        $low = $slice & 0xFFFFFFFF;
        $counterBytes = pack('NN', $high, $low);

        $hmac = hash_hmac('sha1', $counterBytes, $key, true);
        $offset = ord($hmac[19]) & 0x0F;

        $truncated = ((ord($hmac[$offset]) & 0x7F) << 24)
            | ((ord($hmac[$offset + 1]) & 0xFF) << 16)
            | ((ord($hmac[$offset + 2]) & 0xFF) << 8)
            | (ord($hmac[$offset + 3]) & 0xFF);

        $otp = $truncated % (10 ** self::DIGITS);
        return str_pad((string) $otp, self::DIGITS, '0', STR_PAD_LEFT);
    }

    /**
     * Generate current 6-digit TOTP code (used in automated test assertions).
     */
    public function currentCode(string $base32Secret, ?int $timestamp = null): string
    {
        $slice = intdiv($timestamp ?? now()->getTimestamp(), self::PERIOD_SECONDS);
        return $this->generateCodeAtSlice($base32Secret, $slice);
    }

    /**
     * Verify a 6-digit TOTP code with ±1 window tolerance and RFC 6238 §5.2 anti-replay enforcement.
     *
     * @return int|null Returns matched time-slice if valid and unused, or null if invalid/replayed.
     */
    public function verifyCode(
        string $base32Secret,
        string $code,
        ?int $lastUsedSlice = null,
        ?int $timestamp = null,
        int $window = 1
    ): ?int {
        $normalized = (string) preg_replace('/[\s\-]+/', '', $code);
        if (!preg_match('/^\d{6}$/', $normalized)) {
            return null;
        }

        $currentSlice = intdiv($timestamp ?? now()->getTimestamp(), self::PERIOD_SECONDS);
        $offsets = [0];
        for ($i = 1; $i <= $window; $i++) {
            $offsets[] = -$i;
            $offsets[] = $i;
        }

        foreach ($offsets as $offset) {
            $candidateSlice = $currentSlice + $offset;
            if ($candidateSlice < 0) {
                continue;
            }
            // RFC 6238 §5.2: Reject any time-step <= previously accepted time-step (prevents replay!)
            if ($lastUsedSlice !== null && $candidateSlice <= $lastUsedSlice) {
                continue;
            }

            $expected = $this->generateCodeAtSlice($base32Secret, $candidateSlice);
            if (hash_equals($expected, $normalized)) {
                return $candidateSlice;
            }
        }

        return null;
    }

    /**
     * Encrypt TOTP secret at rest using AES-256 + MAC (Laravel Crypt).
     */
    public function encryptSecret(string $plainSecret): string
    {
        return Crypt::encryptString($plainSecret);
    }

    /**
     * Decrypt TOTP secret stored at rest.
     */
    public function decryptSecret(?string $encrypted): ?string
    {
        if ($encrypted === null || $encrypted === '') {
            return null;
        }

        try {
            return Crypt::decryptString($encrypted);
        } catch (\Throwable) {
            return null;
        }
    }

    /**
     * Generate single-use emergency recovery codes (plaintext returned ONCE; only HMAC-SHA256 hashes stored).
     *
     * @return array{plain: list<string>, hashes: list<string>}
     */
    public function generateRecoveryCodes(int $count = 8): array
    {
        $plain = [];
        $hashes = [];
        $alphabetLen = strlen(self::RECOVERY_ALPHABET);

        while (count($plain) < $count) {
            $chars = '';
            for ($i = 0; $i < 8; $i++) {
                $chars .= self::RECOVERY_ALPHABET[random_int(0, $alphabetLen - 1)];
            }
            $formatted = substr($chars, 0, 4) . '-' . substr($chars, 4, 4);
            $hash = $this->hashRecoveryCode($chars);
            if (!in_array($hash, $hashes, true)) {
                $plain[] = $formatted;
                $hashes[] = $hash;
            }
        }

        return [
            'plain' => $plain,
            'hashes' => $hashes,
        ];
    }

    /**
     * Count remaining unused recovery codes from JSON column.
     */
    public function countRemainingRecoveryCodes(?string $storedJson): int
    {
        if (!$storedJson) {
            return 0;
        }
        $decoded = json_decode($storedJson, true);
        return is_array($decoded) ? count($decoded) : 0;
    }

    /**
     * Verify and consume a single-use recovery code in constant time.
     *
     * @return array{hashes_json: string, remaining: int}|null
     */
    public function consumeRecoveryCode(?string $storedJson, string $inputCode): ?array
    {
        if (!$storedJson) {
            return null;
        }

        $hashes = json_decode($storedJson, true);
        if (!is_array($hashes) || empty($hashes)) {
            return null;
        }

        $clean = strtoupper((string) preg_replace('/[^A-Za-z0-9]/', '', $inputCode));
        if (strlen($clean) !== 8) {
            return null;
        }

        $candidateHash = $this->hashRecoveryCode($clean);
        $matchedIndex = null;

        // Evaluate every stored hash to prevent timing side-channel leaks
        foreach ($hashes as $idx => $storedHash) {
            if (is_string($storedHash) && hash_equals($storedHash, $candidateHash)) {
                $matchedIndex = $idx;
            }
        }

        if ($matchedIndex === null) {
            return null;
        }

        unset($hashes[$matchedIndex]);
        $remaining = array_values($hashes);

        return [
            'hashes_json' => json_encode($remaining),
            'remaining' => count($remaining),
        ];
    }

    private function hashRecoveryCode(string $normalizedAlphaNum8): string
    {
        $key = (string) config('app.key');
        if ($key === '') {
            throw new \RuntimeException('APP_KEY is required for recovery code hashing.');
        }

        return hash_hmac('sha256', 'mfa_recovery:' . $normalizedAlphaNum8, $key);
    }

    private function base32Decode(string $secret): string
    {
        $clean = strtoupper((string) preg_replace('/[\s=\-]+/', '', $secret));
        if ($clean === '') {
            throw new InvalidArgumentException('Empty Base32 secret.');
        }

        $buffer = 0;
        $bitsLeft = 0;
        $output = '';

        for ($i = 0, $len = strlen($clean); $i < $len; $i++) {
            $pos = strpos(self::BASE32_ALPHABET, $clean[$i]);
            if ($pos === false) {
                throw new InvalidArgumentException('Invalid Base32 character in TOTP secret.');
            }
            $buffer = ($buffer << 5) | $pos;
            $bitsLeft += 5;
            if ($bitsLeft >= 8) {
                $bitsLeft -= 8;
                $output .= chr(($buffer >> $bitsLeft) & 0xFF);
            }
        }

        return $output;
    }
}
