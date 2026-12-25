<?php
/** Verify the active driver in a new process after installation. */
require '/var/www/html/wp-load.php';
if ( ! is_blog_installed() || sqlite_diagnostics_integration_version() !== SQLITE_DRIVER_VERSION ) {
	throw new RuntimeException( 'Expected an installed site reporting the packaged driver.' );
}
if ( wp_max_upload_size() !== 32 * 1024 * 1024 ) {
	throw new RuntimeException( 'Default WordPress upload limit must be 32 MiB.' );
}
if ( ! defined( 'DB_PATH' ) || ! is_file( DB_PATH ) ) {
	throw new RuntimeException( 'Runtime DB_PATH is missing or invalid.' );
}
$environment = sqlite_diagnostics_environment();
if ( $environment['Database file'] !== DB_PATH ) {
	throw new RuntimeException( 'Diagnostics did not report runtime DB_PATH.' );
}
$driver = $GLOBALS['wpdb']->get_driver();
foreach ( array( 'beginTransaction', 'commit', 'rollBack', 'inTransaction' ) as $method ) {
	if ( ! method_exists( $driver, $method ) ) {
		throw new RuntimeException( "SQLite driver transaction method unavailable: {$method}" );
	}
}
$driver->beginTransaction();
if ( ! $driver->inTransaction() ) {
	throw new RuntimeException( 'SQLite driver did not enter a transaction.' );
}
$driver->rollBack();
echo "WordPress runtime passed\n";
