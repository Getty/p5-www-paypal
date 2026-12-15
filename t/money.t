#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;
use WWW::PayPal;
use WWW::PayPal::API::Orders;
use WWW::PayPal::API::Plans;

# Offline only: create() is stubbed, nothing reaches PayPal.

my $pp = WWW::PayPal->new( client_id => 'test', secret => 'test', sandbox => 1 );

# A value that is no decimal amount is an error before anything is built.
# sprintf would turn '12,50' into 12.00 and 'abc' into 0.00.
my $money = $pp->orders;
for my $bad ( '12,50', 'abc', '', ' 12', '12 ', '1e3', 'Inf', 'NaN', '0x10', '1.', '.5', '--1', '1_000', "12\n" ) {
    my $shown = $bad;
    $shown =~ s/\n/\\n/g;
    eval { $money->money( $bad, 'EUR' ) };
    like $@, qr/not a decimal amount/, "money() rejects '$shown'";
}
eval { $money->money( undef, 'EUR' ) };
like $@, qr/not a decimal amount/, 'money() rejects undef';

is $money->money( '12.5', 'EUR' ), '12.50', 'a decimal string is accepted';
is $money->money( 12, 'EUR' ),     '12.00', 'an integer is accepted';
is $money->money( 9.95, 'EUR' ),   '9.95',  'a number is accepted';
is $money->money( '-3.5', 'EUR' ), '-3.50', 'a negative amount is accepted';
is $money->money( '1000', 'JPY' ), '1000',  'a zero-decimals currency stays without decimals';

# Through the public API: nothing is sent for a bad amount.
my $sent = 0;
{
    no warnings 'redefine';
    local *WWW::PayPal::API::Orders::create = sub { $sent++; return 1 };
    local *WWW::PayPal::API::Plans::create  = sub { $sent++; return 1 };

    my %base = ( currency => 'EUR', return_url => 'https://e.example/r', cancel_url => 'https://e.example/c' );

    eval { $pp->orders->checkout( %base, amount => '12,50' ) };
    like $@, qr/not a decimal amount/, 'checkout dies for an amount of 12,50';

    eval { $pp->orders->checkout( %base, amount => '10.00',
        items => [ { name => 'a', unit_amount => 'abc' } ] ) };
    like $@, qr/not a decimal amount/, 'checkout dies for an item amount that is no number';

    eval { $pp->plans->create_monthly( product_id => 'P1', name => 'M', price => '9,99', currency => 'EUR' ) };
    like $@, qr/not a decimal amount/, 'create_monthly dies for a price of 9,99';

    is $sent, 0, 'no request was made for any of them';
}

done_testing;
