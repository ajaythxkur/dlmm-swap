module sapi_swap::fa_helper {
    use std::string::String;
    use aptos_framework::object::{Self, Object};
    use aptos_framework::fungible_asset::{Self, Metadata, FungibleStore, FungibleAsset};
    use aptos_framework::primary_fungible_store;
    use aptos_framework::event;

    friend sapi_swap::pool;

    #[event]
    struct TokenEvent has drop, store {
        addr: address,
        name: String,
        symbol: String,
        decimals: u8
    }

    public fun create_token_store(obj_signer: &signer, token: Object<Metadata>): Object<FungibleStore> {
        let constructor_ref = &object::create_object_from_object(obj_signer);
        fungible_asset::create_store(constructor_ref, token)
    }

    public(friend) fun emit_token_event(token: Object<Metadata>) {
        let addr = object::object_address(&token);
        let name = fungible_asset::name(token);
        let symbol = fungible_asset::symbol(token);
        let decimals = fungible_asset::decimals(token);
        event::emit(
            TokenEvent {
                addr,
                name,
                symbol,
                decimals
            }
        );
    }

    public fun store_balance(store: Object<FungibleStore>): u64 {
        fungible_asset::balance(store)
    }

    public fun safe_deposit_asset(receiver: address, asset: FungibleAsset) {
        let amount = fungible_asset::amount(&asset);
        if(amount > 0) {
            primary_fungible_store::deposit(receiver, asset);
        } else {
            fungible_asset::destroy_zero(asset);
        };
    }
}