<?php

namespace Tests\Feature\Configuration;

use App\Providers\AppServiceProvider;
use InvalidArgumentException;
use PHPUnit\Framework\Attributes\Test;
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
    public function tests_are_configured_for_the_dedicated_mysql_schema(): void
    {
        $this->assertSame('mysql', config('database.default'));
        $this->assertSame('zylu_ems_testing', config('database.connections.mysql.database'));
        $this->assertSame('utf8mb4_0900_ai_ci', config('database.connections.mysql.collation'));
        $this->assertSame('+00:00', config('database.connections.mysql.timezone'));
    }
}
