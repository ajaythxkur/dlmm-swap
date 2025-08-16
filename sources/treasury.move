module sapi_swap::treasury {
    use std::signer;
    use aptos_framework::object::{Self, Object};
    use aptos_framework::fungible_asset::{Self, Metadata, FungibleStore, FungibleAsset};
    use aptos_framework::event;
    use sapi_swap::fa_helper;
    friend sapi_swap::pool;

    const ENOT_OWNER: u64 = 0;
    const EZERO_AMOUNT: u64 = 1;

    #[resource_group_member(group=aptos_framework::object::ObjectGroup)]
    struct Treasury has key {
        x_store: Object<FungibleStore>,
        y_store: Object<FungibleStore>,
        extend_ref: object::ExtendRef
    }

    #[event]
    struct WithdrawEvent has drop, store {
        amount_x: u64,
        amount_y: u64
    }

    public(friend) fun register(account: &signer, x: Object<Metadata>, y: Object<Metadata>): Object<Treasury> {
        let constructor_ref = &object::create_named_object(account, b"treasury");
        let obj_signer = &object::generate_signer(constructor_ref);
        let extend_ref = object::generate_extend_ref(constructor_ref);
        move_to(obj_signer, Treasury {
            x_store: fa_helper::create_token_store(obj_signer, x),
            y_store: fa_helper::create_token_store(obj_signer, y),
            extend_ref
        });
        object::object_from_constructor_ref<Treasury>(constructor_ref)
    }

    fun get_treasury_addr(creator: &address): address {
        object::create_object_address(creator, b"treasury")
    } 

    public(friend) fun deposit(creator: &address, x_asset: FungibleAsset, y_asset: FungibleAsset) acquires Treasury {
        let treasury = borrow_global_mut<Treasury>(get_treasury_addr(creator));
        fungible_asset::deposit(treasury.x_store, x_asset);
        fungible_asset::deposit(treasury.y_store, y_asset);
    }

    public fun get_balance(creator: address): (u64, u64) acquires Treasury {
        let treasury = borrow_global<Treasury>(get_treasury_addr(&creator));
        (fungible_asset::balance(treasury.x_store), fungible_asset::balance(treasury.y_store))
    }

    public fun withdraw(account: &signer, amount_x: u64, amount_y: u64): (FungibleAsset, FungibleAsset) acquires Treasury {
        // assert!(amount_x > 0 || amount_y > 0, EZERO_AMOUNT);
        // let account_addr = signer::address_of(account);
        // assert!(account_addr == @owner, ENOT_OWNER);
        let treasury = borrow_global_mut<Treasury>(get_treasury_addr(&signer::address_of(account)));
        let treasury_signer = &object::generate_signer_for_extending(&treasury.extend_ref);
        event::emit(WithdrawEvent {
            amount_x,
            amount_y
        });
        (fungible_asset::withdraw(treasury_signer, treasury.x_store, amount_x), fungible_asset::withdraw(treasury_signer, treasury.y_store, amount_y))
    }
}