<?php

namespace Tests\Architecture;

use PHPUnit\Framework\Attributes\Test;
use Tests\Architecture\Support\LayerRules;

/** docs/ARCHITECTURE.md §2: use cases depend on the Domain, never on persistence or HTTP. */
class ApplicationLayerTest extends LayerTestCase
{
    #[Test]
    public function application_does_not_depend_on_persistence_http_or_infrastructure(): void
    {
        $application = $this->requireLayer('app/Application', 'M2');

        $this->assertNoViolations(
            LayerRules::violations($application, LayerRules::applicationForbidden(), self::basePath()),
            'app/Application must not reference Eloquent, HTTP, facades, Infrastructure or Http.',
        );
    }
}
