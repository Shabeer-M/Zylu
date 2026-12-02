<?php

namespace Database\Seeders;

use App\Models\User;
use Illuminate\Database\Seeder;
use RuntimeException;

/**
 * Provisions the single Administrator from the environment (D1; DATABASE_DESIGN §7; SECURITY_DESIGN §4).
 * No authentication logic lives here, and the password is never printed or logged.
 *
 * - Not configured: skipped outside production; refused in production.
 * - Half-configured, invalid email or weak/default password: refused in every environment.
 * - Idempotent: re-running updates the same account (matched by lowercased email).
 */
class AdminUserSeeder extends Seeder
{
    private const MIN_PASSWORD_LENGTH = 12;

    private const DENYLIST = ['password', 'secret', 'changeme', 'admin', 'administrator', 'qwerty', 'letmein', 'welcome', '123456'];

    public function run(): void
    {
        $email = $this->stringOrNull(config('seeding.admin.email'));
        $password = $this->stringOrNull(config('seeding.admin.password'));
        $name = $this->stringOrNull(config('seeding.admin.name')) ?? 'HR Admin';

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

        if (mb_strlen($password) < self::MIN_PASSWORD_LENGTH || $isDenylisted || $normalised === $email) {
            throw new RuntimeException(sprintf(
                'SEED_ADMIN_PASSWORD is too weak: use at least %d characters and no default or common words.',
                self::MIN_PASSWORD_LENGTH,
            ));
        }
    }

    private function stringOrNull(mixed $value): ?string
    {
        return is_string($value) && trim($value) !== '' ? trim($value) : null;
    }
}
