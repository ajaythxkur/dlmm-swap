module sapi_swap::testnet_assets {
    use std::signer::address_of;
    use std::option;
    use std::string::{Self, String};
    use aptos_framework::object::{Self, Object};
    use aptos_framework::fungible_asset::{Self, MintRef, BurnRef, TransferRef, Metadata};
    use aptos_framework::primary_fungible_store;
    use aptos_std::math64;

    #[resource_group_member(group = aptos_framework::object::ObjectGroup)]
    struct ManagedFungibleAsset has key {
        mint_ref: MintRef,
        transfer_ref: TransferRef,
        burn_ref: BurnRef,
    }
    
    const ENOT_OWNER: u64 = 0;

    public entry fun initialize_asset(account: &signer, name: String, symbol: String, decimals: u8) {
        assert!(address_of(account) == @owner, ENOT_OWNER);
        let constructor_ref = &object::create_named_object(account, *string::bytes(&symbol));
        primary_fungible_store::create_primary_store_enabled_fungible_asset(
            constructor_ref,
            option::none(),
            name, 
            symbol, 
            decimals, 
            string::utf8(b"http://example.com/favicon.ico"), /* icon */
            string::utf8(b"http://example.com"), /* project */
        );
        let mint_ref = fungible_asset::generate_mint_ref(constructor_ref);
        let burn_ref = fungible_asset::generate_burn_ref(constructor_ref);
        let transfer_ref = fungible_asset::generate_transfer_ref(constructor_ref);
        let metadata_object_signer = object::generate_signer(constructor_ref);
        move_to(
            &metadata_object_signer,
            ManagedFungibleAsset { mint_ref, transfer_ref, burn_ref }
        ); 
    }

    public entry fun mint(_account: &signer, metadata: Object<Metadata>, receiver: address) acquires ManagedFungibleAsset {
        let managed_fungible_asset = borrow_global<ManagedFungibleAsset>(
            object::object_address(&metadata)
        );
        let decimals = fungible_asset::decimals(metadata);
        let amount = 100 * math64::pow(10, (decimals as u64));
        let fa = fungible_asset::mint(&managed_fungible_asset.mint_ref, amount);
        primary_fungible_store::deposit(receiver, fa);
    }
}