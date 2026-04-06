use strict;
use warnings;
use IO::Socket::INET;
use File::Basename;
use Cwd 'abs_path';

$| = 1;  # Autoflush STDOUT

my $port = $ENV{PORT} || $ARGV[0] || 8080;
my $docroot = dirname(abs_path($0));

my %mime = (
    html => 'text/html; charset=utf-8',
    css  => 'text/css; charset=utf-8',
    js   => 'application/javascript; charset=utf-8',
    json => 'application/json',
    png  => 'image/png',
    jpg  => 'image/jpeg',
    jpeg => 'image/jpeg',
    gif  => 'image/gif',
    svg  => 'image/svg+xml',
    ico  => 'image/x-icon',
    webp => 'image/webp',
    woff => 'font/woff',
    woff2 => 'font/woff2',
    pdf  => 'application/pdf',
);

my $server = IO::Socket::INET->new(
    LocalAddr => '127.0.0.1',
    LocalPort => $port,
    Listen    => 20,
    ReuseAddr => 1,
    Proto     => 'tcp',
) or die "Cannot start server on port $port: $!\n";

print "De Bouana dev server running at http://localhost:$port\n";

$SIG{PIPE} = 'IGNORE';

while (1) {
    my $client = $server->accept();
    next unless $client;

    eval {
        $client->autoflush(1);
        my $request = '';
        my $timeout = 5;
        eval {
            local $SIG{ALRM} = sub { die "timeout\n" };
            alarm $timeout if $^O ne 'MSWin32';
            while (my $line = <$client>) {
                $request .= $line;
                last if $line =~ /^\r?\n$/;
            }
            alarm 0 if $^O ne 'MSWin32';
        };

        my ($method, $path) = $request =~ /^(\w+)\s+(\S+)/;
        $path //= '/';
        $path =~ s/\?.*//;
        $path =~ s/%20/ /g;
        $path = '/index.html' if $path eq '/';

        my $file = "$docroot$path";
        $file =~ s|//|/|g;

        if (-f $file && -r $file) {
            my ($ext) = $file =~ /\.(\w+)$/;
            my $type = $mime{lc($ext // '')} // 'application/octet-stream';
            open my $fh, '<:raw', $file or die "open: $!";
            local $/;
            my $body = <$fh>;
            close $fh;

            my $header = "HTTP/1.1 200 OK\r\n"
                . "Content-Type: $type\r\n"
                . "Content-Length: " . length($body) . "\r\n"
                . "Connection: close\r\n"
                . "Access-Control-Allow-Origin: *\r\n"
                . "Cache-Control: no-cache\r\n"
                . "\r\n";
            print $client $header;
            print $client $body;
        } else {
            my $msg = "404 Not Found: $path";
            my $header = "HTTP/1.1 404 Not Found\r\n"
                . "Content-Type: text/plain\r\n"
                . "Content-Length: " . length($msg) . "\r\n"
                . "Connection: close\r\n"
                . "\r\n";
            print $client $header;
            print $client $msg;
        }
    };
    close $client if $client;
}
