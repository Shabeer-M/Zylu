<?php

namespace Tests\Architecture;

use PHPUnit\Framework\Attributes\Test;
use Tests\Architecture\Support\LayerRules;

/** docs/ARCHITECTURE.md §2: the Domain depends on nothing but PHP itself. */
class DomainIsFrameworkFreeTest extends LayerTestCase
{
    #[Test]
    public function domain_does_not_depend_on_frameworks_or_outer_layers(): void
    {
        $domain = $this->requireLayer('app/Domain', 'M2');

        $this->assertNoViolations(
            LayerRules::violations($domain, LayerRules::domainForbidden(), self::basePath()),
            'app/Domain must not reference Laravel, Eloquent, Carbon, Symfony or outer layers.',
        );
    }
}
