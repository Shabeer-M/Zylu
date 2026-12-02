<?php

declare(strict_types=1);

namespace App\Domain\Shared\Search;

/**
 * A user search term, normalised once: trimmed and with whitespace runs collapsed to one space
 * (API_SPECIFICATION §5.2.1). An empty result means "no search".
 */
final class SearchTerm
{
    private function __construct(public readonly string $value) {}

    public static function fromNullable(?string $input): ?self
    {
        if ($input === null) {
            return null;
        }

        $normalised = trim((string) preg_replace('/\s+/u', ' ', $input));

        return $normalised === '' ? null : new self($normalised);
    }
}
