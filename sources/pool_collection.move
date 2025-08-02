module sapi_swap::pool_collection {
    use std::bcs;
    use std::string::{Self, String};
    use aptos_std::from_bcs;
    use aptos_token_objects::aptos_token::{Self, AptosToken};
    use aptos_framework::object::{Self, Object};
    use aptos_token_objects::property_map; 
    friend sapi_swap::pool;

    const EINVALID_PROPERTY_TYPE: u64 = 0;

    public(friend) fun create(creator: &signer, collection: String): address {
        let aptos_collection = aptos_token::create_collection_object(
            creator,
            string::utf8(b"LP Positions"),
            0xFFFFFFFFFFFFFFFF,
            collection,
            string::utf8(b"https://app.sapi.ag/"),
            false,
            false,
            false,
            false,
            false,
            false,
            false,
            true,
            false,
            0,
            1,
        );
        object::object_address(&aptos_collection)
    }

    public(friend) fun mint(creator: &signer, collection: String, position_idx: u64, pool_addr: address): Object<AptosToken> {
        let property_keys = vector[string::utf8(b"pool_addr"), string::utf8(b"position_idx")];
        let property_types = vector[string::utf8(b"address"), string::utf8(b"u64")];
        let property_values = vector[bcs::to_bytes(&pool_addr), bcs::to_bytes(&position_idx)];
        aptos_token::mint_token_object(
            creator,
            collection,
            string::utf8(b"Sapi LP Position Token"),
            string::utf8(b"Position"),
            string::utf8(b"https://pbs.twimg.com/media/GwZgrADXwAAUT76?format=jpg&name=medium"),
            property_keys,
            property_types,
            property_values,
        )
    }

    public fun get_token_data(token: Object<AptosToken>): (address, u64) {
        (get_pool_addr(&token), get_position_idx(&token))
    }

    public fun get_pool_addr(aptos_token: &Object<AptosToken>): address {
        let (property_type, property_value) = property_map::read(aptos_token, &string::utf8(b"pool_addr"));
        assert!(property_type == string::utf8(b"address"), EINVALID_PROPERTY_TYPE);
        from_bcs::to_address(property_value)
    }

    public fun get_position_idx(aptos_token: &Object<AptosToken>): u64 {
        let (property_type, property_value) = property_map::read(aptos_token, &string::utf8(b"position_idx"));
        assert!(property_type == string::utf8(b"u64"), EINVALID_PROPERTY_TYPE);
        from_bcs::to_u64(property_value)
    }

    public(friend) fun burn(creator: &signer, token: Object<AptosToken>) {
        aptos_token::burn(creator, token);
    }
}