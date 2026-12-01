<?php

namespace Tests\Architecture;

use PHPUnit\Framework\Attributes\Test;
use Tests\Architecture\Support\LayerRules;

/** docs/ARCHITECTURE.md §3.3: controllers delegate to use cases — no models, queries or DB facade. */
class ControllersAreThinTest extends LayerTestCase
{
    #[Test]
    public function controllers_do_not_touch_persistence_directly(): void
    {
        $controllers = $this->requireLayer('app/Http/Controllers', 'M1');

        $this->assertNoViolations(
            LayerRules::violations($controllers, LayerRules::CONTROLLER_FORBIDDEN, self::basePath()),
            'Controllers must not reference Eloquent models, the query builder or the DB facade.',
        );
    }
}
