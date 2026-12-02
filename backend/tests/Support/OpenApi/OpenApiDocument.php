<?php

namespace Tests\Support\OpenApi;

use RuntimeException;
use Symfony\Component\Yaml\Yaml;

/**
 * Loads resources/openapi/openapi.yaml and checks real JSON values against its schemas. A small
 * validator on purpose (type, nullable, enum, required, properties, items, oneOf, $ref, pattern,
 * format date/date-time/email, min/max): enough to prove the examples and schemas describe what
 * Laravel really returns, without adding a JSON-Schema dependency.
 */
final class OpenApiDocument
{
    /** @var array<string, mixed> */
    public readonly array $document;

    public function __construct(?string $path = null)
    {
        $path ??= dirname(__DIR__, 3).'/resources/openapi/openapi.yaml';
        $this->document = Yaml::parseFile($path);
    }

    /**
     * @return array<string, mixed>
     */
    public function resolve(string $ref): array
    {
        $node = $this->document;
        foreach (explode('/', ltrim($ref, '#/')) as $segment) {
            if (! is_array($node) || ! array_key_exists($segment, $node)) {
                throw new RuntimeException("Unresolvable reference {$ref}");
            }
            $node = $node[$segment];
        }

        return $node;
    }

    /**
     * Schema of an operation's response body for the status (resolving $ref responses).
     *
     * @return array<string, mixed>|null
     */
    public function responseSchema(string $path, string $method, int $status): ?array
    {
        $response = $this->document['paths'][$path][strtolower($method)]['responses'][(string) $status] ?? null;
        if ($response === null) {
            throw new RuntimeException("{$method} {$path} documents no {$status} response");
        }
        if (isset($response['$ref'])) {
            $response = $this->resolve($response['$ref']);
        }

        return $response['content']['application/json']['schema'] ?? null;
    }

    /**
     * @param  array<string, mixed>  $schema
     * @return list<string> error messages (empty when valid)
     */
    public function validate(mixed $value, array $schema, string $at = '$'): array
    {
        if (isset($schema['$ref'])) {
            return $this->validate($value, $this->resolve($schema['$ref']), $at);
        }

        if ($value === null) {
            return ($schema['nullable'] ?? false) ? [] : ["{$at}: null is not allowed"];
        }

        if (isset($schema['oneOf'])) {
            $matches = 0;
            foreach ($schema['oneOf'] as $candidate) {
                if ($this->validate($value, $candidate, $at) === []) {
                    $matches++;
                }
            }

            return $matches === 1 ? [] : ["{$at}: matches {$matches} of the oneOf alternatives (expected exactly 1)"];
        }

        $errors = [];
        $type = $schema['type'] ?? null;

        $typeOk = match ($type) {
            'object' => is_array($value) && ! array_is_list($value) || $value === [],
            'array' => is_array($value) && array_is_list($value),
            'string' => is_string($value),
            'integer' => is_int($value),
            'boolean' => is_bool($value),
            'number' => is_int($value) || is_float($value),
            null => true,
            default => throw new RuntimeException("Unsupported type {$type}"),
        };
        if (! $typeOk) {
            return ["{$at}: expected {$type}, got ".get_debug_type($value)];
        }

        if (isset($schema['enum']) && ! in_array($value, $schema['enum'], true)) {
            $errors[] = "{$at}: ".json_encode($value).' is not one of '.json_encode($schema['enum']);
        }
        if (is_string($value)) {
            $errors = [...$errors, ...$this->validateString($value, $schema, $at)];
        }
        if (is_int($value)) {
            if (isset($schema['minimum']) && $value < $schema['minimum']) {
                $errors[] = "{$at}: {$value} is below the minimum {$schema['minimum']}";
            }
            if (isset($schema['maximum']) && $value > $schema['maximum']) {
                $errors[] = "{$at}: {$value} is above the maximum {$schema['maximum']}";
            }
        }
        if ($type === 'array') {
            foreach ($value as $i => $item) {
                $errors = [...$errors, ...$this->validate($item, $schema['items'] ?? [], "{$at}[{$i}]")];
            }
        }
        if ($type === 'object') {
            foreach ($schema['required'] ?? [] as $required) {
                if (! array_key_exists($required, $value)) {
                    $errors[] = "{$at}: missing required property '{$required}'";
                }
            }
            foreach ($value as $key => $item) {
                if (isset($schema['properties'][$key])) {
                    $errors = [...$errors, ...$this->validate($item, $schema['properties'][$key], "{$at}.{$key}")];
                } elseif (isset($schema['additionalProperties']) && is_array($schema['additionalProperties'])) {
                    $errors = [...$errors, ...$this->validate($item, $schema['additionalProperties'], "{$at}.{$key}")];
                } elseif (isset($schema['properties']) && ! isset($schema['additionalProperties'])) {
                    $errors[] = "{$at}: property '{$key}' is returned but not documented";
                }
            }
        }

        return $errors;
    }

    /**
     * @param  array<string, mixed>  $schema
     * @return list<string>
     */
    private function validateString(string $value, array $schema, string $at): array
    {
        $errors = [];
        $format = $schema['format'] ?? null;

        if ($format === 'date' && ! preg_match('/^\d{4}-\d\d-\d\d$/', $value)) {
            $errors[] = "{$at}: '{$value}' is not a date";
        }
        if ($format === 'date-time' && ! preg_match('/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/', $value)) {
            $errors[] = "{$at}: '{$value}' is not an ISO-8601 UTC timestamp";
        }
        if ($format === 'email' && filter_var($value, FILTER_VALIDATE_EMAIL) === false) {
            $errors[] = "{$at}: '{$value}' is not an email";
        }
        if (isset($schema['pattern']) && ! preg_match('/'.str_replace('/', '\/', $schema['pattern']).'/', $value)) {
            $errors[] = "{$at}: '{$value}' does not match {$schema['pattern']}";
        }
        if (isset($schema['maxLength']) && mb_strlen($value) > $schema['maxLength']) {
            $errors[] = "{$at}: longer than {$schema['maxLength']}";
        }

        return $errors;
    }
}
