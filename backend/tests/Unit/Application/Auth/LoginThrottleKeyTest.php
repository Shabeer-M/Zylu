<?php

namespace Tests\Unit\Application\Auth;

use App\Application\Auth\DTOs\LoginThrottleKey;
use PHPUnit\Framework\Attributes\Test;
use PHPUnit\Framework\TestCase;

class LoginThrottleKeyTest extends TestCase
{
    #[Test]
    public function the_email_is_normalised_for_case_and_surrounding_whitespace(): void
    {
        $this->assertSame(
            LoginThrottleKey::for('admin@example.com', '203.0.113.7')->value,
            LoginThrottleKey::for("  Admin@Example.COM\t", '203.0.113.7')->value,
        );
    }

    #[Test]
    public function different_ips_and_different_emails_get_different_keys(): void
    {
        $base = LoginThrottleKey::for('admin@example.com', '203.0.113.7')->value;

        $this->assertNotSame($base, LoginThrottleKey::for('admin@example.com', '203.0.113.8')->value);
        $this->assertNotSame($base, LoginThrottleKey::for('other@example.com', '203.0.113.7')->value);
    }

    #[Test]
    public function the_key_never_contains_the_plaintext_email(): void
    {
        $key = LoginThrottleKey::for('Admin@Example.com', '203.0.113.7')->value;

        $this->assertStringNotContainsStringIgnoringCase('admin@example.com', $key);
        $this->assertMatchesRegularExpression('/^login:[0-9a-f]{64}\|203\.0\.113\.7$/', $key);
    }
}
