<?php

namespace Tests\Feature\Configuration;

use App\Providers\AppServiceProvider;
use InvalidArgumentException;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use Symfony\Component\Process\Process;
use Tests\TestCase;

/**
 * Guards the environment decisions from docs/PLATFORM_CONFIGURATION.md §2 and ADR-002:
 * UTC storage timezone, Asia/Kolkata business timezone, MySQL (not SQLite) for tests.
 */
class EnvironmentConfigurationTest extends TestCase
{
    #[Test]
    public function stored_timestamps_use_utc(): void
    {
        $this->assertSame('UTC', config('app.timezone'));
        $this->assertSame('UTC', date_default_timezone_get());
    }

    #[Test]
    public function business_timezone_is_asia_kolkata(): void
    {
        $this->assertSame('Asia/Kolkata', config('app.business_timezone'));
    }

    #[Test]
    public function an_invalid_business_timezone_fails_fast_at_boot(): void
    {
        config(['app.business_timezone' => 'Mars/Olympus_Mons']);

        $this->expectException(InvalidArgumentException::class);
        $this->expectExceptionMessage('Invalid BUSINESS_TIMEZONE [Mars/Olympus_Mons]');

        (new AppServiceProvider($this->app))->boot();
    }

    #[Test]
    public function the_token_ttl_defaults_to_seven_days(): void
    {
        $this->assertSame(10080, (int) config('auth_tokens.ttl_minutes'));
        $this->assertNull(config('sanctum.expiration'), 'The per-token expires_at is the single expiry mechanism.');
    }

    /**
     * @return array<string, array{0: mixed}>
     */
    public static function validTokenTtls(): array
    {
        return ['one minute' => ['1'], 'default as string' => ['10080'], 'integer' => [60], '365 days' => ['525600']];
    }

    #[Test]
    #[DataProvider('validTokenTtls')]
    public function a_valid_token_ttl_boots(mixed $ttl): void
    {
        config(['auth_tokens.ttl_minutes' => $ttl]);

        (new AppServiceProvider($this->app))->boot();

        $this->addToAssertionCount(1);
    }

    /**
     * M4 decision E: AUTH_TOKEN_TTL_MINUTES set but empty, zero, negative, non-numeric or out of range.
     *
     * @return array<string, array{0: mixed}>
     */
    public static function invalidTokenTtls(): array
    {
        return [
            'empty (KEY=)' => [''],
            'whitespace' => ['  '],
            'null' => [null],
            'zero' => ['0'],
            'integer zero' => [0],
            'negative' => ['-5'],
            'negative integer' => [-5],
            'fractional' => ['1.5'],
            'non-numeric' => ['seven days'],
            'numeric with unit' => ['10080m'],
            'boolean (KEY=true)' => [true],
            'more than 365 days' => ['525601'],
            'float' => [60.0],
        ];
    }

    #[Test]
    #[DataProvider('invalidTokenTtls')]
    public function an_invalid_token_ttl_fails_fast_at_boot(mixed $ttl): void
    {
        config(['auth_tokens.ttl_minutes' => $ttl]);

        $this->expectException(InvalidArgumentException::class);
        $this->expectExceptionMessage('Invalid AUTH_TOKEN_TTL_MINUTES');

        (new AppServiceProvider($this->app))->boot();
    }

    #[Test]
    public function an_empty_token_ttl_in_the_environment_stops_artisan(): void
    {
        $process = new Process([PHP_BINARY, 'artisan', 'about', '--only=environment', '--env=testing'], base_path(), ['AUTH_TOKEN_TTL_MINUTES' => ''], timeout: 60);
        $process->run();

        $this->assertNotSame(0, $process->getExitCode());
        $this->assertStringContainsString('Invalid AUTH_TOKEN_TTL_MINUTES', $process->getOutput().$process->getErrorOutput());
    }

    #[Test]
    public function tests_are_configured_for_the_dedicated_mysql_schema(): void
    {
        $this->assertSame('mysql', config('database.default'));
        $this->assertSame('zylu_ems_testing', config('database.connections.mysql.database'));
        $this->assertSame('utf8mb4_0900_ai_ci', config('database.connections.mysql.collation'));
        $this->assertSame('+00:00', config('database.connections.mysql.timezone'));
    }
}
