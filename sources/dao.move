module sapi_swap::dao {
    use std::signer;
    use aptos_framework::object::{Self, Object};
    use aptos_framework::fungible_asset::{Self, Metadata, FungibleStore, FungibleAsset};
    use aptos_framework::event;
    use sapi_swap::fa_helper;
    friend sapi_swap::pool;

    const ENOT_OWNER: u64 = 0;
    const EZERO_AMOUNT: u64 = 1;

    #[resource_group_member(group=aptos_framework::object::ObjectGroup)]
    struct Dao has key {
        x_store: Object<FungibleStore>,
        y_store: Object<FungibleStore>,
        extend_ref: object::ExtendRef
    }

    #[event]
    struct WithdrawEvent has drop, store {
        amount_x: u64,
        amount_y: u64
    }

    public(friend) fun register(account: &signer, x: Object<Metadata>, y: Object<Metadata>): Object<Dao> {
        let constructor_ref = &object::create_named_object(account, b"dao");
        let obj_signer = &object::generate_signer(constructor_ref);
        let extend_ref = object::generate_extend_ref(constructor_ref);
        move_to(obj_signer, Dao {
            x_store: fa_helper::create_token_store(obj_signer, x),
            y_store: fa_helper::create_token_store(obj_signer, y),
            extend_ref
        });
        object::object_from_constructor_ref<Dao>(constructor_ref)
    }

    fun get_treasury_addr(creator: &address): address {
        object::create_object_address(creator, b"dao")
    } 

    public(friend) fun deposit(creator: &address, x_asset: FungibleAsset, y_asset: FungibleAsset) acquires Dao {
        let dao = borrow_global_mut<Dao>(get_treasury_addr(creator));
        fungible_asset::deposit(dao.x_store, x_asset);
        fungible_asset::deposit(dao.y_store, y_asset);
    }

    public fun get_balance(creator: address): (u64, u64) acquires Dao {
        let dao = borrow_global<Dao>(get_treasury_addr(&creator));
        (fungible_asset::balance(dao.x_store), fungible_asset::balance(dao.y_store))
    }

    public fun withdraw(account: &signer, creator: address, amount_x: u64, amount_y: u64): (FungibleAsset, FungibleAsset) acquires Dao {
        assert!(amount_x > 0 || amount_y > 0, EZERO_AMOUNT);
        let account_addr = signer::address_of(account);
        assert!(account_addr == @owner, ENOT_OWNER);
        let dao = borrow_global_mut<Dao>(get_treasury_addr(&creator));
        let treasury_signer = &object::generate_signer_for_extending(&dao.extend_ref);
        event::emit(WithdrawEvent {
            amount_x,
            amount_y
        });
        (fungible_asset::withdraw(treasury_signer, dao.x_store, amount_x), fungible_asset::withdraw(treasury_signer, dao.y_store, amount_y))
    }
}