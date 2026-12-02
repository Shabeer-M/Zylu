<?php

namespace Tests\Architecture;

use PHPUnit\Framework\Attributes\Test;
use Tests\Architecture\Support\LayerRules;

/**
 * ADR-003 / M4: Sanctum is an Infrastructure detail. Inside app/, only Infrastructure\Auth (the
 * Authenticator adapter) and the User persistence model (HasApiTokens) may reference it.
 */
class SanctumIsConfinedToInfrastructureTest extends LayerTestCase
{
    #[Test]
    public function only_infrastructure_auth_and_the_user_model_reference_sanctum(): void
    {
        $violations = [];

        foreach (['app/Domain', 'app/Application', 'app/Http', 'app/Providers', 'app/Infrastructure/Persistence/Repositories', 'app/Infrastructure/Providers'] as $layer) {
            $violations = [...$violations, ...LayerRules::violations($this->requireLayer($layer), ['Laravel\\Sanctum\\'], self::basePath())];
        }

        $this->assertSame([], $violations, 'Sanctum must stay inside app/Infrastructure/Auth and the User model.');
    }
}
