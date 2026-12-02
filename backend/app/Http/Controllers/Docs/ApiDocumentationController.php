<?php

declare(strict_types=1);

namespace App\Http\Controllers\Docs;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Response;
use Symfony\Component\HttpFoundation\BinaryFileResponse;
use Symfony\Component\Yaml\Yaml;

/**
 * Swagger UI and the raw OpenAPI document. The specification is the hand-authored
 * resources/openapi/openapi.yaml; Swagger UI's own files are served from the composer package, so
 * the page needs no CDN and no copied assets.
 */
final class ApiDocumentationController extends Controller
{
    /** The only Swagger UI files that may be requested, with their content types. */
    private const ASSETS = [
        'swagger-ui.css' => 'text/css',
        'swagger-ui-bundle.js' => 'application/javascript',
        'swagger-ui-standalone-preset.js' => 'application/javascript',
        'favicon-32x32.png' => 'image/png',
    ];

    public function ui(): Response
    {
        $this->ensureEnabled();

        $css = route('docs.asset', ['file' => 'swagger-ui.css'], false);
        $bundle = route('docs.asset', ['file' => 'swagger-ui-bundle.js'], false);
        $preset = route('docs.asset', ['file' => 'swagger-ui-standalone-preset.js'], false);
        $favicon = route('docs.asset', ['file' => 'favicon-32x32.png'], false);
        $spec = route('docs.openapi', [], false);

        $html = <<<HTML
        <!doctype html>
        <html lang="en">
        <head>
            <meta charset="utf-8">
            <meta name="viewport" content="width=device-width, initial-scale=1">
            <title>Zylu Employee Management API</title>
            <link rel="icon" type="image/png" href="{$favicon}">
            <link rel="stylesheet" href="{$css}">
            <style>body{margin:0}.swagger-ui .topbar{display:none}</style>
        </head>
        <body>
            <div id="swagger-ui"></div>
            <script src="{$bundle}"></script>
            <script src="{$preset}"></script>
            <script>
                window.addEventListener('load', function () {
                    window.ui = SwaggerUIBundle({
                        url: '{$spec}',
                        dom_id: '#swagger-ui',
                        deepLinking: true,
                        persistAuthorization: false,
                        presets: [SwaggerUIBundle.presets.apis, SwaggerUIStandalonePreset],
                        layout: 'BaseLayout'
                    });
                });
            </script>
        </body>
        </html>
        HTML;

        return new Response($html, 200, ['Content-Type' => 'text/html; charset=UTF-8']);
    }

    public function asset(string $file): BinaryFileResponse
    {
        $this->ensureEnabled();

        $type = self::ASSETS[$file] ?? null;
        $path = base_path('vendor/swagger-api/swagger-ui/dist/'.$file);

        if ($type === null || ! is_file($path)) {
            abort(404);
        }

        return (new BinaryFileResponse($path, 200, ['Content-Type' => $type]))->setPublic()->setMaxAge(86400);
    }

    public function specification(): JsonResponse
    {
        $this->ensureEnabled();

        /** @var array<string, mixed> $document */
        $document = Yaml::parseFile((string) config('api_docs.specification'));

        return new JsonResponse($document, 200, [], JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE | JSON_PRETTY_PRINT);
    }

    private function ensureEnabled(): void
    {
        if (! config('api_docs.enabled')) {
            abort(404);
        }
    }
}
