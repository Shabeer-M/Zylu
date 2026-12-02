<?php

namespace Tests\Feature\Api\V1\Auth;

use App\Infrastructure\Persistence\Models\User;
use Illuminate\Console\Scheduling\Event;
use Illuminate\Console\Scheduling\Schedule;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use PHPUnit\Framework\Attributes\Test;

/**
 * SECURITY_DESIGN §2.1 / TESTING_STRATEGY §5.5 / AC-19: per-token expires_at = issue time +
 * AUTH_TOKEN_TTL_MINUTES, enforced by Sanctum's guard, and daily pruning of long-expired rows.
 */
class TokenLifecycleTest extends AuthFeatureTestCase
{
    private const TTL = 10080;

    protected function setUp(): void
    {
        parent::setUp();

        $this->travelTo(Carbon::parse('2026-12-01 09:30:00', 'UTC'));
        $this->createAdmin();
    }

    #[Test]
    public function expires_at_is_login_plus_the_ttl_in_the_response_and_the_database(): void
    {
        $response = $this->tokenLogin()->assertOk();

        $this->assertSame('2026-12-08T09:30:00Z', $response->json('data.token.expires_at'));
        $this->assertSame('2026-12-08 09:30:00', DB::table('personal_access_tokens')->value('expires_at'));
    }

    #[Test]
    public function the_configured_ttl_is_used(): void
    {
        config(['auth_tokens.ttl_minutes' => '60']);

        $this->assertSame('2026-12-01T10:30:00Z', $this->tokenLogin()->json('data.token.expires_at'));
    }

    #[Test]
    public function the_token_works_one_minute_before_expiry_and_is_rejected_one_minute_after(): void
    {
        $token = (string) $this->tokenLogin()->json('data.token.access_token');

        $this->travel(self::TTL - 1)->minutes();
        $this->freshRequest()->withToken($token)->getJson('/api/v1/auth/me')->assertOk();

        $this->travel(2)->minutes();
        $this->freshRequest()->withToken($token)->getJson('/api/v1/auth/me')
            ->assertUnauthorized()
            ->assertExactJson(['message' => 'Unauthenticated.', 'code' => 'UNAUTHENTICATED']);
    }

    #[Test]
    public function a_token_row_with_a_past_expires_at_is_rejected(): void
    {
        $token = (string) $this->tokenLogin()->json('data.token.access_token');
        DB::table('personal_access_tokens')->update(['expires_at' => '2026-12-01 09:29:00']);

        $this->freshRequest()->withToken($token)->getJson('/api/v1/auth/me')->assertUnauthorized();
    }

    #[Test]
    public function pruning_deletes_only_tokens_expired_more_than_24_hours_ago(): void
    {
        $user = User::query()->sole();
        foreach (['long-expired' => '-25 hours', 'recently-expired' => '-23 hours', 'valid' => '+1 day'] as $name => $offset) {
            $user->createToken($name, ['*'], Carbon::now()->modify($offset));
        }

        $this->artisan('sanctum:prune-expired', ['--hours' => 24])->assertSuccessful();

        $this->assertSame(['recently-expired', 'valid'], DB::table('personal_access_tokens')->orderBy('name')->pluck('name')->all());
    }

    #[Test]
    public function pruning_is_scheduled_daily(): void
    {
        $events = array_values(array_filter(
            $this->app->make(Schedule::class)->events(),
            fn (Event $event): bool => str_contains((string) $event->command, 'sanctum:prune-expired --hours=24'),
        ));

        $this->assertCount(1, $events);
        $this->assertSame('0 0 * * *', $events[0]->expression);
    }
}
