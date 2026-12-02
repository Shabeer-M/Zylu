<?php

/*
 * FIXTURE — lives in the Clock's own namespace and uses Clock WITHOUT an import (PHP resolves the
 * unqualified name against the namespace). Must be flagged by the "only BusinessDate may depend on
 * Clock" rule. Never autoloaded or executed; excluded from Pint and Larastan.
 */

namespace App\Domain\Shared\Time;

final class SameNamespaceClockConsumer
{
    public function __construct(private readonly Clock $clock) {}

    public function clock(): Clock
    {
        return $this->clock;
    }
}
