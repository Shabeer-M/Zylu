<?php

namespace Tests\Unit\Infrastructure\Time;

use App\Infrastructure\Time\SystemClock;
use Carbon\Carbon;
use InvalidArgumentException;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use PHPUnit\Framework\TestCase;

/**
 * "Today" is the calendar date in the business timezone (Asia/Kolkata, UTC+05:30),
 * regardless of PHP's default timezone (ADR-002 §2).
 */
class SystemClockTest extends TestCase
{
    private string $originalDefaultTimezone;

    protected function setUp(): void
    {
        $this->originalDefaultTimezone = date_default_timezone_get();
    }

    protected function tearDown(): void
    {
        Carbon::setTestNow();
        date_default_timezone_set($this->originalDefaultTimezone);
    }

    /**
     * @return array<string, array{0: string, 1: string}>
     */
    public static function instantsAroundIstMidnight(): array
    {
        return [
            'just before IST midnight' => ['2026-11-30T18:29:59Z', '2026-11-30'],
            'exactly IST midnight' => ['2026-11-30T18:30:00Z', '2026-12-01'],
            '01:30 IST, still 30 Nov in UTC' => ['2026-11-30T20:00:00Z', '2026-12-01'],
            'leap day begins in IST' => ['2028-02-28T18:30:00Z', '2028-02-29'],
            'new year in IST, old year in UTC' => ['2026-12-31T19:00:00Z', '2027-01-01'],
        ];
    }

    #[Test]
    #[DataProvider('instantsAroundIstMidnight')]
    public function it_returns_the_business_date_in_asia_kolkata(string $instantUtc, string $expectedDate): void
    {
        Carbon::setTestNow(Carbon::parse($instantUtc));

        $this->assertSame($expectedDate, (new SystemClock('Asia/Kolkata'))->today()->toString());
    }

    #[Test]
    public function it_does_not_depend_on_phps_default_timezone(): void
    {
        Carbon::setTestNow(Carbon::parse('2026-11-30T20:00:00Z'));

        foreach (['UTC', 'America/Los_Angeles', 'Pacific/Kiritimati'] as $defaultTimezone) {
            date_default_timezone_set($defaultTimezone);

            $this->assertSame('2026-12-01', (new SystemClock('Asia/Kolkata'))->today()->toString(), "Default timezone {$defaultTimezone}");
        }
    }

    #[Test]
    public function a_different_business_timezone_gives_a_different_date_for_the_same_instant(): void
    {
        Carbon::setTestNow(Carbon::parse('2026-11-30T20:00:00Z'));

        $this->assertSame('2026-11-30', (new SystemClock('UTC'))->today()->toString());
        $this->assertSame('2026-12-01', (new SystemClock('Asia/Kolkata'))->today()->toString());
    }

    #[Test]
    public function an_invalid_timezone_is_rejected(): void
    {
        $this->expectException(InvalidArgumentException::class);

        new SystemClock('Mars/Olympus_Mons');
    }
}
