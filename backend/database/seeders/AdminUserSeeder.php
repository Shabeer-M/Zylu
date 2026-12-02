<?php

namespace Database\Seeders;

use App\Infrastructure\Persistence\Models\User;
use Illuminate\Database\Seeder;
use RuntimeException;

/**
 * Provisions the single Administrator from the environment (D1; DATABASE_DESIGN §7; SECURITY_DESIGN §4).
 * No authentication logic lives here, and the password is never printed or logged.
 *
 * - Not configured: skipped outside production; refused in production.
 * - Half-configured, invalid email, whitespace-only or weak/default password: refused in every environment.
 * - Email and name are trimmed; the password is used exactly as configured (never trimmed), so the
 *   value validated and hashed is the value the administrator types.
 * - Idempotent: re-running updates the same account (matched by lowercased email).
 */
class AdminUserSeeder extends Seeder
{
    private const MIN_PASSWORD_LENGTH = 12;

    private const DENYLIST = ['password', 'secret', 'changeme', 'admin', 'administrator', 'qwerty', 'letmein', 'welcome', '123456'];

    public function run(): void
    {
        $email = $this->trimmedOrNull(config('seeding.admin.email'));
        $password = $this->exactOrNull(config('seeding.admin.password'));
        $name = $this->trimmedOrNull(config('seeding.admin.name')) ?? 'HR Admin';

        if ($password !== null && trim($password) === '') {
            throw new RuntimeException('SEED_ADMIN_PASSWORD must not be blank or whitespace-only.');
        }

        if ($email === null && $password === null) {
            if (app()->environment('production')) {
                throw new RuntimeException('SEED_ADMIN_EMAIL and SEED_ADMIN_PASSWORD are required in production.');
            }

            $this->command?->warn('AdminUserSeeder skipped: SEED_ADMIN_EMAIL and SEED_ADMIN_PASSWORD are not set.');

            return;
        }

        if ($email === null || $password === null) {
            throw new RuntimeException('Set both SEED_ADMIN_EMAIL and SEED_ADMIN_PASSWORD, or neither.');
        }

        $email = strtolower($email);

        if (filter_var($email, FILTER_VALIDATE_EMAIL) === false) {
            throw new RuntimeException('SEED_ADMIN_EMAIL is not a valid email address.');
        }

        $this->assertStrongPassword($password, $email);

        // The User model's `hashed` cast stores a bcrypt hash, never the plain value.
        User::query()->updateOrCreate(['email' => $email], ['name' => $name, 'password' => $password]);

        $this->command?->info("Administrator {$email} provisioned.");
    }

    private function assertStrongPassword(string $password, string $email): void
    {
        $normalised = strtolower($password);
        $isDenylisted = array_filter(self::DENYLIST, fn (string $weak) => str_contains($normalised, $weak)) !== [];
        $equalsEmail = trim($normalised) === $email;

        if (mb_strlen($password) < self::MIN_PASSWORD_LENGTH || $isDenylisted || $equalsEmail) {
            throw new RuntimeException(sprintf(
                'SEED_ADMIN_PASSWORD is too weak: use at least %d characters and no default or common words.',
                self::MIN_PASSWORD_LENGTH,
            ));
        }
    }

    private function trimmedOrNull(mixed $value): ?string
    {
        return is_string($value) && trim($value) !== '' ? trim($value) : null;
    }

    /** Unset or empty means "not configured"; anything else is returned byte for byte. */
    private function exactOrNull(mixed $value): ?string
    {
        return is_string($value) && $value !== '' ? $value : null;
    }
}
