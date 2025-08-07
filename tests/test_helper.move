#[test_only]
module sapi_swap::test_helper {
    use std::option;
    use std::string;
    use aptos_framework::object;
    use aptos_framework::primary_fungible_store;
    use aptos_framework::fungible_asset::{Self, MintRef, TransferRef, BurnRef, Metadata};

    public fun create_fungible_asset(
        creator: &signer,
        seed: vector<u8>,
        decimals: u8
    ): (MintRef, TransferRef, BurnRef, object::Object<Metadata>) {
        let constructor_ref = &object::create_named_object(creator, seed);
        // Create FA
        let (mint_ref, transfer_ref, burn_ref) =  init_test_metadata_with_primary_store_enabled(constructor_ref, decimals);
        // Get FA Metadata from ConstructorRef
        let metadata = object::object_from_constructor_ref<Metadata>(constructor_ref);
        (mint_ref, transfer_ref, burn_ref, metadata)
    }

    public fun init_test_metadata_with_primary_store_enabled(
        constructor_ref: &object::ConstructorRef,
        decimals: u8
    ): (MintRef, TransferRef, BurnRef) {
        primary_fungible_store::create_primary_store_enabled_fungible_asset(
            constructor_ref,
            option::some(10000000000000000), // max supply
            string::utf8(b"TEST COIN"),
            string::utf8(b"@T"),
            decimals,
            string::utf8(b"http://example.com/icon"),
            string::utf8(b"http://example.com"),
        );
        let mint_ref = fungible_asset::generate_mint_ref(constructor_ref);
        let burn_ref = fungible_asset::generate_burn_ref(constructor_ref);
        let transfer_ref = fungible_asset::generate_transfer_ref(constructor_ref);
        (mint_ref, transfer_ref, burn_ref)
    }
}