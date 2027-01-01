<?php
/** Check the optional overlay without creating containers or reading site data. */
chdir( dirname( __DIR__ ) );

function render_wordpress_service( bool $debug ): array {
	$files = '-f docker-compose.yml';
	if ( $debug ) {
		$files .= ' -f docker-compose.xdebug.yml';
	}
	exec( "docker compose $files config --format json", $lines, $status );
	if ( 0 !== $status ) {
		throw new RuntimeException( "Could not render $files" );
	}
	return json_decode( implode( "\n", $lines ), true, 512, JSON_THROW_ON_ERROR )['services']['wordpress'];
}

putenv( 'SQLITE_WORDPRESS_BASE_IMAGE=' );
$base = render_wordpress_service( false );
$local = render_wordpress_service( true );
if ( 'soulteary/sqlite-wordpress:dev' !== $local['build']['args']['SQLITE_WORDPRESS_BASE_IMAGE'] ) {
	throw new RuntimeException( 'Expected the local development image by default' );
}

putenv( 'SQLITE_WORDPRESS_BASE_IMAGE=sqlite-wordpress:custom-test' );
$dev = render_wordpress_service( true );
if ( $base['image'] === $dev['image'] || 'sqlite-wordpress-local:xdebug' !== $dev['image']
	|| realpath( 'dev/xdebug' ) !== $dev['build']['context']
	|| getenv( 'SQLITE_WORDPRESS_BASE_IMAGE' ) !== $dev['build']['args']['SQLITE_WORDPRESS_BASE_IMAGE'] ) {
	throw new RuntimeException( 'Expected a separate local Xdebug build' );
}
foreach ( array( 'ports', 'volumes', 'environment', 'restart' ) as $key ) {
	if ( $dev[ $key ] !== $base[ $key ] ) {
		throw new RuntimeException( "Xdebug changed the default $key" );
	}
}
echo "Xdebug Compose checks passed\n";
