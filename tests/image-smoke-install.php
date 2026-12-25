<?php
/** Install a disposable offline site before running tests that load wp-load.php. */
define( 'WP_INSTALLING', true );
define( 'WP_HTTP_BLOCK_EXTERNAL', true );
define( 'DISABLE_WP_CRON', true );
require '/var/www/html/wp-load.php';
require_once ABSPATH . 'wp-admin/includes/upgrade.php';

if ( is_blog_installed() ) {
	throw new RuntimeException( 'Expected an empty smoke test site.' );
}

add_filter( 'pre_wp_mail', '__return_true' );
$result = wp_install( 'Smoke test', 'tester', 'smoke@example.invalid', false, '', wp_generate_password( 32 ) );
if ( empty( $result['user_id'] ) ) {
	throw new RuntimeException( 'WordPress installation failed.' );
}
echo "WordPress installation passed\n";
