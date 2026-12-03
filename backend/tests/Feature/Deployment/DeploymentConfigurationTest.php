<?php

namespace Tests\Feature\Deployment;

use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use Symfony\Component\Yaml\Yaml;
use Tests\TestCase;

/**
 * Static checks of the deployment templates (deploy/, .dockerignore, .env.production.example).
 *
 * Docker was not available when they were written, so these do NOT prove the image builds. They
 * stop the specific defects found in review from coming back: missing storage directories, an
 * Apache that ignores .htaccess, unpinned versions, a build that needs a secret the blueprint cannot
 * supply, and risky proxy trust. The Apache directives were additionally exercised against a real
 * Apache 2.4 (docs/DEPLOYMENT.md section 12).
 */
class DeploymentConfigurationTest extends TestCase
{
    private function root(string $path = ''): string
    {
        return dirname(base_path()).'/'.$path;
    }

    private function read(string $path): string
    {
        $contents = file_get_contents($this->root($path));
        $this->assertNotFalse($contents, "{$path} must exist");

        return $contents;
    }

    /**
     * @return array<string, array{0: string}>
     */
    public static function files(): array
    {
        return [
            'Dockerfile' => ['deploy/Dockerfile'],
            'entrypoint' => ['deploy/docker-entrypoint.sh'],
        ];
    }

    // ---- 1. storage directories --------------------------------------------------------------

    /**
     * @return array<string, array{0: string}>
     */
    public static function writableDirectories(): array
    {
        return [
            'framework cache' => ['storage/framework/cache'],
            'framework sessions' => ['storage/framework/sessions'],
            'framework views' => ['storage/framework/views'],
            'logs' => ['storage/logs'],
            'bootstrap cache' => ['bootstrap/cache'],
        ];
    }

    #[Test]
    #[DataProvider('writableDirectories')]
    public function the_image_and_the_entrypoint_create_every_directory_laravel_writes_to(string $directory): void
    {
        $this->assertMatchesRegularExpression('/mkdir -p[^\n]*'.preg_quote($directory, '/').'/', $this->read('deploy/Dockerfile'), "the Dockerfile must create {$directory}");
        $this->assertMatchesRegularExpression('/mkdir -p[^\n]*'.preg_quote($directory, '/').'/', $this->read('deploy/docker-entrypoint.sh'), "the entrypoint must recreate {$directory}");
    }

    #[Test]
    public function the_directories_are_owned_by_the_web_user_and_nothing_is_world_writable(): void
    {
        $dockerfile = $this->read('deploy/Dockerfile');

        $this->assertStringContainsString('chown -R www-data:www-data storage bootstrap/cache', $dockerfile);
        $this->assertDoesNotMatchRegularExpression('/chmod[^\n]*\b(777|a\+w|o\+w|ugo\+w|a=rwx)/', $dockerfile);
        $this->assertDoesNotMatchRegularExpression('/chmod[^\n]*\b(777|a\+w|o\+w)/', $this->read('deploy/docker-entrypoint.sh'));
        $this->assertStringContainsString('chown -R www-data:www-data storage bootstrap/cache', $this->read('deploy/docker-entrypoint.sh'));
    }

    #[Test]
    public function the_build_context_excludes_secrets_but_the_directories_do_not_depend_on_it(): void
    {
        $ignore = $this->read('.dockerignore');

        foreach (['**/.env', '**/.env.*', 'backend/vendor', '.git'] as $pattern) {
            $this->assertStringContainsString($pattern, $ignore);
        }
        // The two committed templates are the only env files allowed into the context.
        $this->assertStringContainsString('!**/.env.example', $ignore);
        $this->assertStringContainsString('!**/.env.production.example', $ignore);
        // Excluding storage/framework is fine ONLY because the Dockerfile and entrypoint recreate it.
        $this->assertStringContainsString('backend/storage/framework', $ignore);
    }

    // ---- 2. Apache ---------------------------------------------------------------------------

    #[Test]
    public function apache_serves_laravels_public_directory_and_honours_htaccess(): void
    {
        $site = $this->read('deploy/apache/000-default.conf');

        $this->assertStringContainsString('DocumentRoot /var/www/html/public', $site);
        $this->assertMatchesRegularExpression('#<Directory /var/www/html/public>.*?AllowOverride All.*?</Directory>#s', $site, 'public/.htaccess is ignored without AllowOverride All');
        $this->assertMatchesRegularExpression('#<Directory /var/www/html/public>.*?Require all granted.*?</Directory>#s', $site);
        $this->assertMatchesRegularExpression('#<Directory /var/www/html/public>.*?Options -Indexes#s', $site, 'no directory listings');
        $this->assertStringContainsString('<VirtualHost *:${PORT}>', $site);
        $this->assertMatchesRegularExpression('#<FilesMatch "\^\\\\\.">\s*Require all denied#', $site, 'dotfiles are denied');
        $this->assertStringContainsString('ServerTokens Prod', $site);
        $this->assertStringContainsString('Listen ${PORT}', $this->read('deploy/apache/ports.conf'));
    }

    #[Test]
    public function the_dockerfile_enables_rewrite_and_installs_the_apache_configuration(): void
    {
        $dockerfile = $this->read('deploy/Dockerfile');

        $this->assertMatchesRegularExpression('/a2enmod[^\n]*\brewrite\b/', $dockerfile);
        $this->assertStringContainsString('COPY deploy/apache/000-default.conf /etc/apache2/sites-available/000-default.conf', $dockerfile);
        $this->assertStringContainsString('COPY deploy/apache/ports.conf /etc/apache2/ports.conf', $dockerfile);
        $this->assertMatchesRegularExpression('/^ENV PORT=80$/m', $dockerfile);
        // The old approach (sed-ing the default site and ports) is gone.
        $this->assertStringNotContainsString('APACHE_DOCUMENT_ROOT', $dockerfile);
    }

    #[Test]
    public function laravels_own_htaccess_is_the_one_apache_will_read(): void
    {
        $htaccess = $this->read('backend/public/.htaccess');

        $this->assertStringContainsString('RewriteEngine On', $htaccess);
        $this->assertStringContainsString('index.php', $htaccess);
    }

    // ---- 6 and 8. build configuration and pinned versions -----------------------------------

    #[Test]
    public function versions_are_pinned_and_consistent_with_the_project(): void
    {
        $dockerfile = $this->read('deploy/Dockerfile');

        $this->assertMatchesRegularExpression('/^ARG FLUTTER_VERSION=3\.47\.9$/m', $dockerfile, 'Flutter is pinned to 3.47.9, not a channel');
        $this->assertStringContainsString('flutter --version | grep -q "Flutter ${FLUTTER_VERSION}"', $dockerfile, 'the build must fail if the SDK is another version');
        $this->assertDoesNotMatchRegularExpression('/flutter:(stable|latest|beta)|FROM [^\n]*:latest/', $dockerfile);

        preg_match('/^ARG PHP_VERSION=(\d+\.\d+)$/m', $dockerfile, $php);
        $this->assertNotEmpty($php, 'PHP_VERSION must be pinned to a major.minor series');
        $composerJson = json_decode($this->read('backend/composer.json'), true, flags: JSON_THROW_ON_ERROR);
        preg_match('/\^(\d+\.\d+)/', (string) $composerJson['require']['php'], $required);
        $this->assertGreaterThanOrEqual(0, version_compare($php[1], $required[1]), "the image's PHP {$php[1]} must satisfy composer.json ({$composerJson['require']['php']})");
        $this->assertGreaterThanOrEqual(0, version_compare(PHP_VERSION, $required[1]));

        $this->assertMatchesRegularExpression('/^ARG COMPOSER_VERSION=2\.\d+$/m', $dockerfile);
        $this->assertStringContainsString('FROM php:${PHP_VERSION}-apache', $dockerfile);
    }

    #[Test]
    public function the_documentation_states_the_same_versions_as_the_dockerfile(): void
    {
        $docs = $this->read('docs/DEPLOYMENT.md');

        foreach (['3.47.9', 'PHP_VERSION', 'COMPOSER_VERSION', 'FLUTTER_VERSION'] as $needle) {
            $this->assertStringContainsString($needle, $docs);
        }
    }

    #[Test]
    public function the_build_needs_no_secret_only_the_public_https_api_url(): void
    {
        $dockerfile = $this->read('deploy/Dockerfile');

        $this->assertStringNotContainsString('--mount=type=secret', $dockerfile);
        $this->assertStringNotContainsString('prodconfig', $dockerfile);
        $this->assertMatchesRegularExpression('/^ARG API_BASE_URL$/m', $dockerfile);
        foreach (['APP_KEY', 'DB_PASSWORD', 'DB_USERNAME', 'DB_HOST', 'SEED_ADMIN_PASSWORD'] as $secret) {
            $this->assertDoesNotMatchRegularExpression('/^\s*(ARG|ENV)\s+'.$secret.'\b/m', $dockerfile, "{$secret} must never be a build argument or baked into an image layer");
        }
    }

    /**
     * @return array<string, array{0: string, 1: bool}>
     */
    public static function apiUrls(): array
    {
        return [
            'https host' => ['https://zylu-ems.onrender.com/api/v1', true],
            'https with port' => ['https://app.example.com:8443/api/v1', true],
            'http is refused' => ['http://zylu-ems.onrender.com/api/v1', false],
            'empty' => ['', false],
            'no scheme' => ['zylu-ems.onrender.com/api/v1', false],
            'quote injection' => ['https://x.test/api/v1"},{"APP_ENV":"dev', false],
            'space' => ['https://x.test/api v1', false],
            'shell metacharacters' => ['https://x.test/$(id)', false],
            'query string' => ['https://x.test/api/v1?a=b', false],
        ];
    }

    #[Test]
    #[DataProvider('apiUrls')]
    public function the_dockerfiles_api_url_validation_accepts_https_only(string $url, bool $accepted): void
    {
        preg_match("/grep -Eq '([^']+)'/", $this->read('deploy/Dockerfile'), $match);
        $this->assertNotEmpty($match, 'the Dockerfile must validate API_BASE_URL with grep -Eq');

        $process = proc_open(['grep', '-Eq', $match[1]], [0 => ['pipe', 'r'], 1 => ['pipe', 'w'], 2 => ['pipe', 'w']], $pipes);
        $this->assertIsResource($process);
        fwrite($pipes[0], $url);
        fclose($pipes[0]);
        $status = proc_close($process);

        $this->assertSame($accepted ? 0 : 1, $status, "'{$url}'");
    }

    #[Test]
    public function every_build_argument_without_a_default_is_supplied_by_the_render_blueprint(): void
    {
        $dockerfile = $this->read('deploy/Dockerfile');
        $globalDefaults = [];
        preg_match_all('/^ARG (\w+)=/m', $dockerfile, $withDefault);
        foreach ($withDefault[1] as $name) {
            $globalDefaults[$name] = true;
        }
        preg_match_all('/^ARG (\w+)$/m', $dockerfile, $declared);
        $required = array_values(array_unique(array_filter($declared[1], fn (string $name): bool => ! isset($globalDefaults[$name]))));

        $blueprint = Yaml::parse($this->read('deploy/render.yaml'));
        $keys = array_column($blueprint['services'][0]['envVars'], 'key');

        $this->assertSame(['API_BASE_URL'], $required, 'the only build input is the public API URL');
        foreach ($required as $name) {
            $this->assertContains($name, $keys, "render.yaml must supply the build argument {$name}");
        }
    }

    #[Test]
    public function the_render_blueprint_is_consistent_with_the_dockerfile_and_the_environment_template(): void
    {
        $blueprint = Yaml::parse($this->read('deploy/render.yaml'));
        $service = $blueprint['services'][0];

        $this->assertSame('docker', $service['runtime']);
        $this->assertFileExists($this->root(ltrim((string) $service['dockerfilePath'], './')));
        $this->assertSame('.', $service['dockerContext']);
        $this->assertSame('/up', $service['healthCheckPath']);
        $this->assertFalse($service['autoDeploy'], 'production changes only when the operator decides');

        $template = $this->read('backend/.env.production.example');
        $byKey = [];
        foreach ($service['envVars'] as $variable) {
            $byKey[$variable['key']] = $variable;
            if ($variable['key'] !== 'API_BASE_URL') {
                $this->assertMatchesRegularExpression('/^'.preg_quote($variable['key'], '/').'=/m', $template, "{$variable['key']} must be documented in .env.production.example");
            }
        }

        foreach (['APP_KEY', 'DB_HOST', 'DB_PORT', 'DB_DATABASE', 'DB_USERNAME', 'DB_PASSWORD', 'APP_URL', 'SANCTUM_STATEFUL_DOMAINS', 'API_BASE_URL'] as $placeholder) {
            $this->assertArrayHasKey($placeholder, $byKey);
            $this->assertFalse($byKey[$placeholder]['sync'], "{$placeholder} is entered in the dashboard, never committed");
            $this->assertArrayNotHasKey('value', $byKey[$placeholder]);
        }
        $this->assertSame('true', $byKey['SESSION_SECURE_COOKIE']['value']);
        $this->assertSame('false', $byKey['APP_DEBUG']['value']);
        $this->assertSame('production', $byKey['APP_ENV']['value']);
    }

    #[Test]
    public function the_deployment_templates_contain_no_real_secrets(): void
    {
        foreach (['deploy/Dockerfile', 'deploy/render.yaml', 'deploy/docker-entrypoint.sh', 'backend/.env.production.example'] as $file) {
            $contents = $this->read($file);
            $this->assertDoesNotMatchRegularExpression('/base64:[A-Za-z0-9+\/=]{20,}/', $contents, $file);
            $this->assertDoesNotMatchRegularExpression('/\b\d+\|[A-Za-z0-9]{30,}/', $contents, $file);
            $this->assertDoesNotMatchRegularExpression('/BEGIN (RSA |EC )?PRIVATE KEY/', $contents, $file);
        }
        $template = $this->read('backend/.env.production.example');
        $this->assertMatchesRegularExpression('/^APP_KEY=<[^>]+>$/m', $template);
        $this->assertMatchesRegularExpression('/^DB_PASSWORD=<[^>]+>$/m', $template);
        $this->assertMatchesRegularExpression('/^SEED_ADMIN_PASSWORD=<[^>]+>$/m', $template);
    }

    // ---- 5. proxy trust ----------------------------------------------------------------------

    #[Test]
    public function production_templates_do_not_trust_every_proxy(): void
    {
        $blueprint = Yaml::parse($this->read('deploy/render.yaml'));
        $byKey = array_column($blueprint['services'][0]['envVars'], null, 'key');

        $this->assertSame('private', $byKey['TRUSTED_PROXIES']['value']);
        $this->assertMatchesRegularExpression('/^TRUSTED_PROXIES=private$/m', $this->read('backend/.env.production.example'));
        $this->assertDoesNotMatchRegularExpression('/^TRUSTED_PROXIES=\*/m', $this->read('backend/.env.production.example'));
        $this->assertStringContainsString('Login failed.', $this->read('backend/.env.production.example'), 'the template tells the operator how to verify the client IP');
    }

    // ---- entrypoint safety -------------------------------------------------------------------

    #[Test]
    public function the_entrypoint_never_touches_the_database(): void
    {
        $entrypoint = $this->read('deploy/docker-entrypoint.sh');

        $this->assertDoesNotMatchRegularExpression('/artisan\s+(migrate|db:)/', $entrypoint);
        $this->assertStringContainsString('set -eu', $entrypoint);
        $this->assertStringContainsString('exec "$@"', $entrypoint);
    }
}
