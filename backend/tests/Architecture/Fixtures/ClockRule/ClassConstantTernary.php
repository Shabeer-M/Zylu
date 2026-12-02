<?php

/*
 * FIXTURE — class constants and members followed by a ternary must not be mistaken for class names
 * (`Limits::MAX ? $this->a() : Limits::MIN`). Only Limits is a class reference. Never executed.
 */

namespace App\Domain\Shared\Time;

final class ClassConstantTernary
{
    public function pick(bool $flag): int
    {
        return Limits::MAX ? $this->value() : Limits::MIN;
    }

    private function value(): int
    {
        return $this->other?->count ?? 0;
    }
}
