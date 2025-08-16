module sapi_swap::pool {
    use std::signer;
    use std::vector;
    use std::option;
    use std::string::{Self, String};
    use std::table::{Self, Table};
    use aptos_std::string_utils;
    use aptos_std::simple_map::{Self, SimpleMap};
    use aptos_framework::object::{Self, Object};
    use aptos_framework::fungible_asset::{Self, FungibleStore, Metadata, FungibleAsset};
    use aptos_framework::event;
    use aptos_framework::timestamp;
    use aptos_token_objects::aptos_token;
    use sapi_swap::fee_config::{Self, FeeParams};
    use sapi_swap::rewarder::{Self, RewarderManager};
    use sapi_swap::tree_math::{Self, BinsTree};
    use sapi_swap::emergency::{Self, assert_is_emergency};
    use sapi_swap::pool_collection;
    use sapi_swap::fa_helper;
    use sapi_swap::bin_math;
    use sapi_swap::fp64_math;
    use sapi_swap::treasury;
    use sapi_swap::dao;
    friend sapi_swap::router;

    const ENOT_OWNER: u64 = 0;
    const EEXCEED_MAX_BIN_ID: u64 = 1;
    const EINVALID_BIN_STEP: u64 = 2;
    const EINVALID_INPUTS_LEN: u64 = 3;
    const EPOOL_LOCKED: u64 = 4;
    const EZERO_INPUT_AMOUNT: u64 = 5;
    const ECURRENT_LIQ_ZERO: u64 = 6;
    const EZERO_LIQUIDTY_MINTED: u64 = 7;
    const EZERO_EFFECTIVE_AMOUNT: u64 = 8;
    const EEXCEEDED_PROVIDED_AMOUNT: u64 = 9;
    const EINVALID_OUTPUT_LEN: u64 = 10;
    const ENOT_LP_OWNER: u64 = 11;
    const EINVALID_POSITION_IDX: u64 = 12;
    const EBIN_NOT_FOUND: u64 = 13;
    const EPOOL_NOT_FOUND: u64 = 14;
    const EEXCEED_MAX_PERCENTAGE: u64 = 15;
    const ECLOSEST_BIN_NOT_FOUND: u64 = 16;
    const EINSUFFICIENT_LIQUIDITY: u64 = 17;
    const EZERO_OUTPUT_AMOUNT: u64 = 18;
    const ESAME_ASSETS: u64 = 19;

    // Constants
    const MAX_BIN_ID: u32 = 1 << 24;
    const SCALING_FACTOR: u128 = 1 << 64;
    const APP_SEED: vector<u8> = b"joe";

    #[resource_group_member(group=aptos_framework::object::ObjectGroup)]
    struct Cap has key {
        extend_ref: object::ExtendRef
    }

    struct Bin has store {
        reserves_x: u64,
        reserves_y: u64,
        liquidity_gross: u128,
        fee_growth_x: u128,
        fee_growth_y: u128
    }

    #[resource_group_member(group=aptos_framework::object::ObjectGroup)]
    struct Pool has key {
        x_store: Object<FungibleStore>,
        y_store: Object<FungibleStore>,
        active_bin_id: u32,
        bin_step: u32,
        bins: Table<u32, Bin>,
        fee_params: FeeParams,
        rewarder: RewarderManager,
        collection: String,
        locked: bool,
        tree: BinsTree,
        positions: SimpleMap<u64, vector<Position>>,
        position_idx: u64,
        extend_ref: object::ExtendRef
    }

    struct Position has store, copy, drop {
        bin_id: u32,
        liquidity: u128,
        fee_growth_x_checkpoint: u128,
        fee_growth_y_checkpoint: u128,
        fee_owed_x: u128,
        fee_owed_y: u128,
    }

    #[event]
    struct CreateFeeParamsEvent has drop, store {
        pool_addr: address,
        base_factor: u128,
        filter_period: u64,
        decay_period: u64,
        reduction_factor: u32,
        variable_fee_control: u32,
        protocol_share: u128,
        max_volatility_accum: u32,
    }

    #[event]
    struct CreatePoolEvent has drop, store {
        addr: address,
        x_addr: address,
        y_addr: address,
        active_bin_id: u32,
        bin_step: u32,
        collection_name: String,
        collection_addr: address,
        ts: u64
    }

    #[event]
    struct CreatePositionEvent has drop, store {
        addr: address,
        pool_addr: address,
        position_idx: u64,
        positions: vector<Position>,
        reserves_x: u64,
        reserves_y: u64,
        lp_addr: address,
        ts: u64
    }

    #[event]
    struct UpdatePositionEvent has drop, store {
        addr: address,
        pool_addr: address,
        position_idx: u64,
        positions: vector<Position>,
        reserves_x: u64,
        reserves_y: u64,
        ts: u64
    }

    #[event]
    struct BurnPositionEvent has drop, store {
        addr: address,
        pool_addr: address,
        position_idx: u64,
        reserves_x: u64,
        reserves_y: u64,
        ts: u64
    }

    #[event]
    struct ClaimFeeEvent has drop, store {
        addr: address,
        pool_addr: address,
        position_idx: u64,
        positions: vector<Position>,
        claim_x: u64,
        claim_y: u64
    }

    #[event]
    struct SwapEvent has drop, store {
        pool_addr: address,
        bin_step: u32,
        x_addr: address,
        y_addr: address,
        x_in: u64,
        x_out: u64,
        y_in: u64,
        y_out: u64,
        y_for_x: bool,
        active_bin_id: u32,
        reserves_x: u64,
        reserves_y: u64,
        ts: u64
    }

    #[event]
    struct SwapInnerEvent has drop, store {
        bin_ids: vector<u32>,
        volatility_accum: vector<u32>,
        x_in: vector<u64>,
        x_out: vector<u64>,
        y_in: vector<u64>,
        y_out: vector<u64>,
        fees_x: vector<u64>,
        fees_y: vector<u64>,
        dao_fees_x: vector<u64>,
        dao_fees_y: vector<u64>
    }

    #[event]
    struct SwapInnerEventV2 has drop, store {
        bin_ids: vector<u32>,
        volatility_accum: vector<u32>,
        x_in: vector<u64>,
        x_out: vector<u64>,
        y_in: vector<u64>,
        y_out: vector<u64>,
        fees_x: vector<u64>,
        fees_y: vector<u64>,
        dao_fees_x: vector<u64>,
        dao_fees_y: vector<u64>,
        volatility_ref: vector<u32>,
        index_ref: vector<u32>
    }

    struct BinEntry has store, drop, copy {
        bin_id: u32,
        pool_addr: address,
        reserves_x: u64,
        reserves_y: u64,
        liquidity_gross: u128,
        fee_growth_x: u128,
        fee_growth_y: u128
    }

    #[event]
    struct BinUpdated has drop, store, copy {
       bins: vector<BinEntry>, 
    }

    public fun initialize(account: &signer, max_protocol_fee: u128) {
        assert!(signer::address_of(account) == @owner, ENOT_OWNER);
        let constructor_ref = &object::create_named_object(account, APP_SEED);
        let obj_signer = &object::generate_signer(constructor_ref);
        let extend_ref = object::generate_extend_ref(constructor_ref);
        fee_config::initialize(account, max_protocol_fee);
        emergency::initialize(account);
        move_to(obj_signer, Cap { extend_ref });
    }

    fun get_cap_addr(): address {
        object::create_object_address(&@owner, APP_SEED)
    }

    inline fun get_cap_signer(): signer acquires Cap {
        object::generate_signer_for_extending(
            &borrow_global<Cap>(
                get_cap_addr()
            ).extend_ref
        )
    }

    public(friend) fun register_pool(
        token_x: Object<Metadata>, 
        token_y: Object<Metadata>, 
        active_bin_id: u32, 
        bin_step: u32, 
        base_factor: u128, 
        filter_period: u64, 
        decay_period: u64, 
        reduction_factor: u32, 
        variable_fee_control: u32, 
        max_volatility_accum: u32, 
        protocol_share: u128
    ): Object<Pool> acquires Cap {
        assert_is_emergency();
        assert!(active_bin_id <= MAX_BIN_ID, EEXCEED_MAX_BIN_ID);
        assert!(bin_step > 0 && bin_step < 10000, EINVALID_BIN_STEP); 
        let x_addr = object::object_address(&token_x);
        let y_addr = object::object_address(&token_y);
        assert!(x_addr != y_addr, ESAME_ASSETS);
        let pool_seeds = *get_pool_seeds(x_addr, y_addr, base_factor, bin_step);
        let cap_signer = &get_cap_signer();
        let pool_constructor_ref = &object::create_named_object(cap_signer, pool_seeds);
        let pool_signer = &object::generate_signer(pool_constructor_ref);
        let pool_addr = object::address_from_constructor_ref(pool_constructor_ref);
        let fee_params = fee_config::create_fee_params(base_factor, bin_step, filter_period, decay_period, reduction_factor, variable_fee_control, max_volatility_accum, protocol_share);
        event::emit(CreateFeeParamsEvent {
            pool_addr,
            base_factor,
            filter_period,
            decay_period,
            reduction_factor,
            variable_fee_control,
            protocol_share,
            max_volatility_accum,
        });
        let collection_name = create_collection_name(token_x, token_y, base_factor, bin_step);
        let collection_addr = pool_collection::create(pool_signer, collection_name);
        let pool = Pool {
            x_store: fa_helper::create_token_store(pool_signer, token_x),
            y_store: fa_helper::create_token_store(pool_signer, token_y),
            active_bin_id,
            bin_step,
            bins: table::new(),
            fee_params,
            rewarder: rewarder::create_rewarder_manager(),
            collection: collection_name,
            locked: false,
            tree: tree_math::create_tree(),
            positions: simple_map::create(),
            position_idx: 0,
            extend_ref: object::generate_extend_ref(pool_constructor_ref),
        };
        move_to(pool_signer, pool);
        treasury::register(pool_signer, token_x, token_y);
        dao::register(pool_signer, token_x, token_y);
        event::emit(CreatePoolEvent {
            addr: pool_addr,
            x_addr,
            y_addr,
            active_bin_id,
            bin_step,
            collection_name,
            collection_addr,
            ts: timestamp::now_seconds()
        });
        fa_helper::emit_token_event(token_x);
        fa_helper::emit_token_event(token_y);
        object::object_from_constructor_ref<Pool>(pool_constructor_ref)
    }

     inline fun get_pool_seeds(
        token_x: address,
        token_y: address,
        base_factor: u128,
        bin_step: u32,
    ): &vector<u8> {
        let seed = string_utils::format4(
            &b"{}-{}-{}-{}", 
            token_x,
            token_y,
            base_factor,
            bin_step,
        );
        string::bytes(&seed)
    }

    fun create_collection_name(
        token_x: Object<Metadata>,
        token_y: Object<Metadata>,
        base_factor: u128,
        bin_step: u32
    ): String {
        let token_x_symbol = fungible_asset::symbol(token_x);
        let token_y_symbol = fungible_asset::symbol(token_y);
        let name = string::utf8(b"");
        string::append(&mut name, token_x_symbol);
        string::append_utf8(&mut name, b"-");
        string::append(&mut name, token_y_symbol);
        let suffix = string_utils::format2(
            &b"-{}-{}", 
            base_factor,
            bin_step,
        );
        string::append(&mut name, suffix);
        name
    }

    public(friend) fun create_position(
        pool_obj: Object<Pool>,
        asset_x: FungibleAsset,
        asset_y: FungibleAsset,
        bin_ids: vector<u32>,
        liq_x: vector<u64>,
        liq_y: vector<u64>,
        lp_addr: address
    ): (FungibleAsset, FungibleAsset, Object<aptos_token::AptosToken>) acquires Pool { 
        assert_is_emergency();
        let bin_len = vector::length(&bin_ids);
        assert!(bin_len > 0 && bin_len == vector::length(&liq_x) && bin_len == vector::length(&liq_y), EINVALID_INPUTS_LEN);
        let pool_addr = object::object_address(&pool_obj);
        let pool = borrow_global_mut<Pool>(pool_addr);
        assert_is_locked(pool.locked);
        let (refund_amount_x, refund_amount_y, positions) = mint_bins(pool, fungible_asset::amount(&asset_x), fungible_asset::amount(&asset_y), bin_ids, liq_x, liq_y);
        assert!(bin_len == vector::length(&positions), EINVALID_OUTPUT_LEN);
        pool.position_idx = pool.position_idx + 1;
        simple_map::add(&mut pool.positions, pool.position_idx, positions);
        let pool_signer = &object::generate_signer_for_extending(&pool.extend_ref);
        let aptos_token = pool_collection::mint(pool_signer, pool.collection, pool.position_idx, pool_addr);
        object::transfer(pool_signer, aptos_token, lp_addr);
        let refund_asset_x = fungible_asset::extract(&mut asset_x, refund_amount_x);
        let refund_asset_y = fungible_asset::extract(&mut asset_y, refund_amount_y);
        fungible_asset::deposit(pool.x_store, asset_x);
        fungible_asset::deposit(pool.y_store, asset_y);
        event::emit(CreatePositionEvent {
            addr: object::object_address(&aptos_token),
            pool_addr,
            position_idx: pool.position_idx,
            positions,
            reserves_x: fa_helper::store_balance(pool.x_store),
            reserves_y: fa_helper::store_balance(pool.y_store),
            lp_addr,
            ts: timestamp::now_seconds()
        });
        (refund_asset_x, refund_asset_y, aptos_token)
    }

    fun mint_bins(pool: &mut Pool, amount_x: u64, amount_y: u64, bin_ids: vector<u32>, liq_x: vector<u64>, liq_y: vector<u64>): (u64, u64, vector<Position>) {
        let bin_updated_event = BinUpdated { bins: vector::empty<BinEntry>() };
        let x_unspent = amount_x;
        let y_unspent = amount_y;
        let x_used = 0;
        let y_used = 0;
        let positions = vector::empty<Position>();
        let i = 0;
        while(i < vector::length(&bin_ids)) {
            let bin_id = *vector::borrow(&bin_ids, i);
            assert!(bin_id <= MAX_BIN_ID, EEXCEED_MAX_BIN_ID);
            if(!table::contains(&pool.bins, bin_id)) {
                table::add(&mut pool.bins, bin_id, Bin {
                    reserves_x: 0,
                    reserves_y: 0,
                    liquidity_gross: 0,
                    fee_growth_x: 0,
                    fee_growth_y: 0
                });
            };
            if(!tree_math::contains(&pool.tree, bin_id)) {
                tree_math::add_to_tree(&mut pool.tree, bin_id);
            };
            let bin = table::borrow_mut(&mut pool.bins, bin_id);
            let (liquidity, in_amount_x, in_amount_y) = update_bin(bin, bin_id, pool.active_bin_id, pool.bin_step, *vector::borrow(&liq_x, i), *vector::borrow(&liq_y, i));
            x_unspent = x_unspent - in_amount_x;
            y_unspent = y_unspent - in_amount_y;
            x_used = x_used + in_amount_x;
            y_used = y_used + in_amount_y;
            let position = Position {
                bin_id,
                liquidity,
                fee_growth_x_checkpoint: bin.fee_growth_x,
                fee_growth_y_checkpoint: bin.fee_growth_y,
                fee_owed_x: 0,
                fee_owed_y: 0
            };
            vector::push_back(&mut positions, position);
            vector::push_back(&mut bin_updated_event.bins, BinEntry {
                bin_id,
                pool_addr: object::address_from_extend_ref(&pool.extend_ref),
                reserves_x: bin.reserves_x,
                reserves_y: bin.reserves_y,
                liquidity_gross: bin.liquidity_gross,
                fee_growth_x: bin.fee_growth_x,
                fee_growth_y: bin.fee_growth_y
            });
            i = i + 1;
        };
        assert!(x_unspent + x_used <= amount_x && y_unspent + y_used <= amount_y, EEXCEEDED_PROVIDED_AMOUNT);
        event::emit(bin_updated_event);
        (x_unspent, y_unspent, positions)
    }

    fun assert_is_locked(locked: bool) {
        assert!(locked == false, EPOOL_LOCKED);
    }

    fun update_bin(bin: &mut Bin, bin_id: u32, active_bin_id: u32, bin_step: u32, amount_x: u64, amount_y: u64): (u128, u64, u64) {
        if(amount_x == 0 && amount_y == 0) {
            return (0, 0, 0)
        };
        let price = bin_math::get_price_from_bin_id_fp64(bin_id, bin_step);
        let (liquidity, eff_in_x, eff_in_y) = calculate_shares_and_effective_amounts_in(bin.reserves_x, bin.reserves_y, amount_x, amount_y, price, bin.liquidity_gross);
        if(bin_id != active_bin_id) {
            bin_math::assert_correct_liq_direction(eff_in_x, eff_in_y, active_bin_id, bin_id);
        };
        assert!(liquidity != 0, EZERO_LIQUIDTY_MINTED);
        assert!(eff_in_x != 0 || eff_in_y != 0, EZERO_EFFECTIVE_AMOUNT);
        bin.reserves_x = bin.reserves_x + eff_in_x;
        bin.reserves_y = bin.reserves_y + eff_in_y;
        bin.liquidity_gross = bin.liquidity_gross + liquidity;
        (liquidity, eff_in_x, eff_in_y)
    }

    fun calculate_shares_and_effective_amounts_in(reserves_x: u64, reserves_y: u64, amount_x: u64, amount_y: u64, price: u128, net_shares: u128): (u128, u64, u64) {
        assert!(amount_x != 0 || amount_y != 0, EZERO_INPUT_AMOUNT);
        let shares = bin_math::get_liquidity_fp64(amount_x, amount_y, price);
        let current_shares = bin_math::get_liquidity_fp64(reserves_x, reserves_y, price);
        if(net_shares == 0 || current_shares == 0 || shares == 0) {
            return ((shares >> 64), amount_x, amount_y)
        };
        assert!(current_shares != 0, ECURRENT_LIQ_ZERO);
        let lp_shares = ((((shares as u256) * (net_shares as u256)) / (current_shares as u256)) as u128);
        let (x_in, y_in) = bin_math::compute_effective_amounts_in(
            lp_shares,
            fp64_math::mul_div_round_up(
                lp_shares,
                current_shares,
                net_shares
            ),
            amount_x,
            amount_y,
            price
        );
        (lp_shares, x_in, y_in)
    }

    public fun update_position(
        pos_token: Object<aptos_token::AptosToken>,
        asset_x: FungibleAsset,
        asset_y: FungibleAsset,
        liq_x: vector<u64>,
        liq_y: vector<u64>,
    ): (FungibleAsset, FungibleAsset) acquires Pool {
        assert_is_emergency();
        let (pool_addr, position_idx) = pool_collection::get_token_data(pos_token);
        let pool = borrow_global_mut<Pool>(pool_addr);
        assert_is_locked(pool.locked);
        let positions = *simple_map::borrow(&pool.positions, &position_idx);
        // assert!(position.idx == position_idx, EINVALID_POSITION_IDX);
        let pos_len = vector::length(&positions);
        assert!(pos_len == vector::length(&liq_x) && pos_len == vector::length(&liq_y), EINVALID_INPUTS_LEN);
        let amount_x = fungible_asset::amount(&asset_x);
        let amount_y = fungible_asset::amount(&asset_y);
        assert!(amount_x != 0 || amount_y != 0, EZERO_INPUT_AMOUNT);
        // Modify bins and update liquidity
        let (refund_amount_x, refund_amount_y, positions) = modify_bins(
            pool,
            amount_x,
            amount_y,
            positions,
            liq_x,
            liq_y
        );

        simple_map::upsert(&mut pool.positions, position_idx, positions);
        // Extract refund assets
        let refund_asset_x = fungible_asset::extract(&mut asset_x, refund_amount_x);
        let refund_asset_y = fungible_asset::extract(&mut asset_y, refund_amount_y);

        // Deposit remaining assets into the pool
        fungible_asset::deposit(pool.x_store, asset_x);
        fungible_asset::deposit(pool.y_store, asset_y);

        // Emit event
        event::emit(UpdatePositionEvent {
            addr: object::object_address(&pos_token),
            pool_addr,
            position_idx,
            positions,
            reserves_x: fa_helper::store_balance(pool.x_store),
            reserves_y: fa_helper::store_balance(pool.y_store),
            ts: timestamp::now_seconds()
        });

        (refund_asset_x, refund_asset_y)
    }

    fun modify_bins(pool: &mut Pool, amount_x: u64, amount_y: u64, positions: vector<Position>, liq_x: vector<u64>, liq_y: vector<u64>): (u64, u64, vector<Position>) {
        let bin_updated_event = BinUpdated { bins: vector::empty<BinEntry>() };
        let x_unspent = amount_x;
        let y_unspent = amount_y;
        let x_used = 0;
        let y_used = 0;
        let i = 0;
        while(i < vector::length(&positions)) {
            let position = vector::borrow_mut(&mut positions, i);
            assert!(table::contains(&pool.bins, position.bin_id), EBIN_NOT_FOUND);
           
            let x_in = *vector::borrow(&liq_x, i); 
            let y_in = *vector::borrow(&liq_y, i);
            if(x_in == 0 && y_in == 0) {
                i = i + 1;
                continue;
            };
            if(!tree_math::contains(&pool.tree, position.bin_id)) {
                tree_math::add_to_tree(&mut pool.tree, position.bin_id);
            };
            let bin = table::borrow_mut(&mut pool.bins, position.bin_id);
            update_position_fee(bin, position);
            let (liquidity, in_amount_x, in_amount_y) = update_bin(bin, position.bin_id, pool.active_bin_id, pool.bin_step, x_in, y_in);
            x_unspent = x_unspent - in_amount_x;
            y_unspent = y_unspent - in_amount_y;
            x_used = x_used + in_amount_x;
            y_used = y_used + in_amount_y;
            position.liquidity = position.liquidity + liquidity;
            vector::push_back(&mut bin_updated_event.bins, BinEntry {
                bin_id: position.bin_id,
                pool_addr: object::address_from_extend_ref(&pool.extend_ref),
                reserves_x: bin.reserves_x,
                reserves_y: bin.reserves_y,
                liquidity_gross: bin.liquidity_gross,
                fee_growth_x: bin.fee_growth_x,
                fee_growth_y: bin.fee_growth_y
            });
            i = i + 1;
        };
        assert!(x_unspent + x_used <= amount_x && y_unspent + y_used <= amount_y, EEXCEEDED_PROVIDED_AMOUNT);
        event::emit(bin_updated_event);
        (x_unspent, y_unspent, positions)
    }

    fun update_position_fee(bin: &Bin, position: &mut Position) {
        let delta_x = bin.fee_growth_x - position.fee_growth_x_checkpoint;
        position.fee_owed_x = position.fee_owed_x + (delta_x * position.liquidity) / SCALING_FACTOR;
        let delta_y = bin.fee_growth_y - position.fee_growth_y_checkpoint;
        position.fee_owed_y = position.fee_owed_y + (delta_y * position.liquidity) / SCALING_FACTOR;
        position.fee_growth_x_checkpoint = bin.fee_growth_x;
        position.fee_growth_y_checkpoint = bin.fee_growth_y;
    }

    public(friend) fun withdraw(
        pos_token: Object<aptos_token::AptosToken>,
        withdraw_percentage: vector<u64>,
        withdraw_x: bool,
        withdraw_y: bool,
    ):(FungibleAsset, FungibleAsset) acquires Pool {
        assert_is_emergency();
        let (pool_addr, position_idx) = pool_collection::get_token_data(pos_token);
        let pool = borrow_global_mut<Pool>(pool_addr);
        assert_is_locked(pool.locked);
        let positions = *simple_map::borrow(&mut pool.positions, &position_idx);
        assert!(vector::length(&positions) == vector::length(&withdraw_percentage), EINVALID_INPUTS_LEN);
        let (amount_x, amount_y, positions) = burn_bins(pool, positions, withdraw_percentage, withdraw_x, withdraw_y);
        let (claim_x, claim_y, _) = claim(pool, positions);
        simple_map::upsert(&mut pool.positions, position_idx, positions);
        let pool_signer = &object::generate_signer_for_extending(&pool.extend_ref);
        let asset_x = fungible_asset::withdraw(pool_signer, pool.x_store, amount_x);
        let asset_y = fungible_asset::withdraw(pool_signer, pool.y_store, amount_y);
        let (fees_token_x, fees_token_y) = treasury::withdraw(pool_signer, claim_x, claim_y);
        fungible_asset::merge(&mut asset_x, fees_token_x);
        fungible_asset::merge(&mut asset_y, fees_token_y);
        // Emit event
        event::emit(UpdatePositionEvent {
            addr: object::object_address(&pos_token),
            pool_addr,
            position_idx,
            positions,
            reserves_x: fa_helper::store_balance(pool.x_store),
            reserves_y: fa_helper::store_balance(pool.y_store),
            ts: timestamp::now_seconds()
        });

        (asset_x, asset_y)

    }

    fun burn_bins(pool: &mut Pool, positions: vector<Position>, withdraw_percentage: vector<u64>, withdraw_x: bool, withdraw_y: bool): (u64, u64, vector<Position>) {
        let bin_updated_event = BinUpdated { bins: vector::empty<BinEntry>() };
        let amount_x = 0;
        let amount_y = 0;
        let i = 0;
        while(i < vector::length(&positions)) {
            let position = vector::borrow_mut(&mut positions, i);
            assert!(table::contains(&pool.bins, position.bin_id), EBIN_NOT_FOUND);
            let percentage = *vector::borrow(&withdraw_percentage, i);
            assert!(percentage <= 10000, EEXCEED_MAX_PERCENTAGE);
            if (
                percentage == 0 || 
                position.liquidity == 0 ||
                (position.bin_id == pool.active_bin_id && (!withdraw_x || !withdraw_y)) ||
                (position.bin_id > pool.active_bin_id && !withdraw_y) ||
                (position.bin_id < pool.active_bin_id && !withdraw_x)
            ) {
                i = i + 1;
                continue;
            };

            let share_amount = (position.liquidity * (percentage as u128)) / 10000;
            let bin = table::borrow_mut(&mut pool.bins, position.bin_id);
            update_position_fee(bin, position);
            let (x_out, y_out, empty_bin) = withdraw_bin(bin, share_amount);
            if(empty_bin) {
                // let Bin { reserves_x: _, reserves_y: _, liquidity:_, fee_growth_outside_x:_, fee_growth_outside_y:_ } = table::remove(&mut pool.bins, bin_id);
                tree_math::remove_from_tree(&mut pool.tree, position.bin_id);
            };
            vector::push_back(&mut bin_updated_event.bins, BinEntry {
                bin_id: position.bin_id,
                pool_addr: object::address_from_extend_ref(&pool.extend_ref),
                reserves_x: bin.reserves_x,
                reserves_y: bin.reserves_y,
                liquidity_gross: bin.liquidity_gross,
                fee_growth_x: bin.fee_growth_x,
                fee_growth_y: bin.fee_growth_y
            });
            position.liquidity = position.liquidity - share_amount;
            amount_x = amount_x + x_out;
            amount_y = amount_y + y_out;
            i = i + 1;
        };
        event::emit(bin_updated_event);
        (amount_x, amount_y, positions)
    }

    fun withdraw_bin(bin: &mut Bin, share: u128): (u64, u64, bool) {
        let (amount_x, amount_y) = bin_math::get_amounts_out_from_shares(bin.reserves_x, bin.reserves_y, share, bin.liquidity_gross);
        bin.reserves_x = bin.reserves_x - amount_x;
        bin.reserves_y = bin.reserves_y - amount_y;
        bin.liquidity_gross = bin.liquidity_gross - share;
        let empty_bin = bin.reserves_x == 0 && bin.reserves_y == 0 && bin.liquidity_gross == 0;
        (amount_x, amount_y, empty_bin)
    }

    public(friend) fun close_position(
        pos_token: Object<aptos_token::AptosToken>,
    ): (FungibleAsset, FungibleAsset) acquires Pool {
        assert_is_emergency();
        let (pool_addr, position_idx) = pool_collection::get_token_data(pos_token);
        let pool = borrow_global_mut<Pool>(pool_addr);
        assert_is_locked(pool.locked);
        let positions = *simple_map::borrow(&mut pool.positions, &position_idx);
        let withdraw_percentage = vector::empty<u64>();
        vector::for_each(positions, |_| {
            vector::push_back(&mut withdraw_percentage, 10000);
        });
        let (amount_x, amount_y, positions) = burn_bins(pool, positions, withdraw_percentage, true, true);
        let (claim_x, claim_y, _) = claim(pool, positions);
        std::debug::print(&string::utf8(b"amounts close"));
        std::debug::print(&amount_x);
        std::debug::print(&amount_y);
        std::debug::print(&claim_x);
        std::debug::print(&claim_y);
        simple_map::remove(&mut pool.positions, &position_idx);
        let pool_signer = &object::generate_signer_for_extending(&pool.extend_ref);
        let asset_x = fungible_asset::withdraw(pool_signer, pool.x_store, amount_x);
        let asset_y = fungible_asset::withdraw(pool_signer, pool.y_store, amount_y);
        let (fees_token_x, fees_token_y) = treasury::withdraw(pool_signer, claim_x, claim_y);
        fungible_asset::merge(&mut asset_x, fees_token_x);
        fungible_asset::merge(&mut asset_y, fees_token_y);
        pool_collection::burn(pool_signer, pos_token);
        // Emit event
        event::emit(BurnPositionEvent {
            addr: object::object_address(&pos_token),
            pool_addr,
            position_idx,
            reserves_x: fa_helper::store_balance(pool.x_store),
            reserves_y: fa_helper::store_balance(pool.y_store),
            ts: timestamp::now_seconds()
        });

        (asset_x, asset_y)
    }

    public(friend) fun claim_fees(pos_token: Object<aptos_token::AptosToken>): (FungibleAsset, FungibleAsset) acquires Pool {
        assert_is_emergency();
        let (pool_addr, position_idx) = pool_collection::get_token_data(pos_token);
        let pool = borrow_global_mut<Pool>(pool_addr);
        assert_is_locked(pool.locked);
        let positions = *simple_map::borrow(&mut pool.positions, &position_idx);
        let (claim_x, claim_y, positions) = claim(pool, positions);
        simple_map::upsert(&mut pool.positions, position_idx, positions);
        event::emit(ClaimFeeEvent {
            addr: object::object_address(&pos_token),
            pool_addr: pool_addr,
            position_idx,
            positions,
            claim_x,
            claim_y
        });
        let pool_signer = &object::generate_signer_for_extending(&pool.extend_ref);
        treasury::withdraw(pool_signer, claim_x, claim_y)
    }

    fun claim(pool: &mut Pool, positions: vector<Position>): (u64, u64, vector<Position>) {
        let amount_x = 0;
        let amount_y = 0;
        let i = 0;
        while(i < vector::length(&positions)) {
            let position = vector::borrow_mut(&mut positions, i);
            assert!(table::contains(&pool.bins, position.bin_id), EBIN_NOT_FOUND);
            let bin = table::borrow_mut(&mut pool.bins, position.bin_id);
            update_position_fee(bin, position);
            amount_x = amount_x + position.fee_owed_x;
            amount_y = amount_y + position.fee_owed_y;
            position.fee_owed_x = 0;
            position.fee_owed_y = 0;
            i = i + 1;
        };
        ((amount_x as u64), (amount_y as u64), positions)
    }

    public(friend) fun swap_x_for_y(pool_obj: Object<Pool>, asset: FungibleAsset): FungibleAsset acquires Pool {
        let amount_x= fungible_asset::amount(&asset);
        assert!(amount_x > 0, EZERO_INPUT_AMOUNT);
        let pool_addr = object::object_address(&pool_obj);
        let pool = borrow_global_mut<Pool>(
            pool_addr
        );
        let token_y = fungible_asset::store_metadata(pool.y_store);
        let (asset_x, asset_y) = swap_inner(pool, asset, fungible_asset::zero(token_y), false);
        fungible_asset::destroy_zero(asset_x);
        event::emit(SwapEvent {
            pool_addr: object::object_address(&pool_obj),
            x_addr: object::object_address(
                &fungible_asset::store_metadata(pool.x_store)
            ),
            y_addr: object::object_address(
                &fungible_asset::store_metadata(pool.y_store)
            ),
            bin_step: pool.bin_step,
            x_in: amount_x,
            x_out: 0,
            y_in: 0,
            y_out: fungible_asset::amount(&asset_y),
            y_for_x: false,
            active_bin_id: pool.active_bin_id,
            reserves_x: fungible_asset::balance(pool.x_store),
            reserves_y: fungible_asset::balance(pool.y_store),
            ts: timestamp::now_seconds()
        });
        asset_y
    }

    fun swap_inner(pool: &mut Pool, asset_x: FungibleAsset, asset_y: FungibleAsset, y_for_x: bool): (FungibleAsset, FungibleAsset) {
        assert_is_emergency();
        assert_is_locked(pool.locked);
        let bin_updated_event = BinUpdated { bins: vector::empty<BinEntry>() };
        let swap_inner_event = SwapInnerEventV2 {
            bin_ids: vector::empty<u32>(),
            volatility_accum: vector::empty<u32>(),
            x_in: vector::empty<u64>(),
            x_out: vector::empty<u64>(),
            y_in: vector::empty<u64>(),
            y_out: vector::empty<u64>(),
            fees_x: vector::empty<u64>(),
            fees_y: vector::empty<u64>(),
            dao_fees_x: vector::empty<u64>(),
            dao_fees_y: vector::empty<u64>(),
            volatility_ref: vector::empty<u32>(),
            index_ref: vector::empty<u32>()
        };
        let out = 0;
        let in = if(y_for_x) {
            fungible_asset::amount(&asset_y)
        } else {
            fungible_asset::amount(&asset_x)
        };
        let remaining = in;
        let fees_x = 0;
        let fees_y = 0;
        let dao_fees_x = 0;
        let dao_fees_y = 0;
        fee_config::update_references(&mut pool.fee_params, pool.active_bin_id);
        if(!tree_math::contains(&pool.tree, pool.active_bin_id)) {
            let bin_id_opt = tree_math::find_first_bin(&pool.tree, pool.active_bin_id, !y_for_x);
            assert!(option::is_some(&bin_id_opt), ECLOSEST_BIN_NOT_FOUND);
            let bin_id = option::destroy_some(bin_id_opt);
            pool.active_bin_id = bin_id;
        };
        let active_bin_id = pool.active_bin_id;
        loop {
            let bin = table::borrow_mut(&mut pool.bins, active_bin_id);
            std::debug::print(&active_bin_id);
            if((y_for_x && bin.reserves_x > 0) || (!y_for_x && bin.reserves_y > 0)) {
                let (max_in, max_out, exact_fee_x, exact_fee_y) = get_amounts(bin, &pool.fee_params, pool.bin_step, active_bin_id, y_for_x, remaining);
                if(max_out > 0) {
                    vector::push_back(&mut swap_inner_event.bin_ids, active_bin_id);
                    vector::push_back(&mut swap_inner_event.volatility_accum, fee_config::update_volatility_accumulator(&mut pool.fee_params, active_bin_id));
                    vector::push_back(&mut swap_inner_event.volatility_ref, fee_config::get_volatility_ref(&pool.fee_params));
                    vector::push_back(&mut swap_inner_event.index_ref, fee_config::get_index_ref(&pool.fee_params));
                    remaining = remaining - max_in;
                    out = out + max_out;
                    let (protocol_fees_x, protocol_fees_y) = fee_config::get_protocol_fee_amount_x_y(&pool.fee_params, exact_fee_x, exact_fee_y);

                    if(y_for_x) {
                        max_in = max_in - exact_fee_y;
                        if(protocol_fees_y > 0) {
                            dao_fees_y = dao_fees_y + protocol_fees_y;
                            exact_fee_y = exact_fee_y - protocol_fees_y;
                        };
                        bin.reserves_x = bin.reserves_x - max_out;
                        bin.reserves_y = bin.reserves_y + max_in;
                        bin.fee_growth_y = bin.fee_growth_y + ((exact_fee_y as u128) * SCALING_FACTOR) / bin.liquidity_gross;
                        fees_y = fees_y + exact_fee_y;
                        vector::push_back(&mut swap_inner_event.x_out, max_out);
                        vector::push_back(&mut swap_inner_event.y_in, max_in);
                        vector::push_back(&mut swap_inner_event.fees_y, exact_fee_y);
                        vector::push_back(&mut swap_inner_event.dao_fees_y, protocol_fees_y);
                        // bin.fee_growth_x += (f_x * SCALING_FACTOR) / bin.liquidity_gross;
                    } else {
                        max_in = max_in - exact_fee_x;
                        if(protocol_fees_x > 0) {
                            dao_fees_x = dao_fees_x + protocol_fees_x;
                            exact_fee_x = exact_fee_x - protocol_fees_x;
                        };
                        bin.reserves_y = bin.reserves_y - max_out;
                        bin.reserves_x = bin.reserves_x + max_in;
                        bin.fee_growth_x = bin.fee_growth_x +  ((exact_fee_x as u128) * SCALING_FACTOR) / bin.liquidity_gross;
                        fees_x = fees_x + exact_fee_x;
                        vector::push_back(&mut swap_inner_event.y_out, max_out);
                        vector::push_back(&mut swap_inner_event.x_in, max_in);
                        vector::push_back(&mut swap_inner_event.fees_x, exact_fee_x);
                        vector::push_back(&mut swap_inner_event.dao_fees_x, protocol_fees_x);
                    };
                    vector::push_back(&mut bin_updated_event.bins, BinEntry {
                        bin_id: active_bin_id,
                        pool_addr: object::address_from_extend_ref(&pool.extend_ref),
                        reserves_x: bin.reserves_x,
                        reserves_y: bin.reserves_y,
                        liquidity_gross: bin.liquidity_gross,
                        fee_growth_x: bin.fee_growth_x,
                        fee_growth_y: bin.fee_growth_y
                    });
                };
            };
            event::emit(bin_updated_event);
            // std::debug::print(&remaining);
            if(remaining == 0) {
                break;
            };
            let bin_id_opt = tree_math::find_first_bin(&pool.tree, active_bin_id, !y_for_x);
            assert!(option::is_some(&bin_id_opt), ECLOSEST_BIN_NOT_FOUND);
            let bin_id = option::destroy_some(bin_id_opt);
            pool.active_bin_id = bin_id;
            active_bin_id = bin_id;
        };

        assert!(out > 0, EZERO_OUTPUT_AMOUNT);
        let pool_signer = &object::generate_signer_for_extending(&pool.extend_ref);
        let metadata_x = fungible_asset::store_metadata(pool.x_store);
        let metadata_y = fungible_asset::store_metadata(pool.y_store);
        let (asset_out_x, asset_out_y) = if(y_for_x) {
            // Treasury deposit
            treasury::deposit(
                &signer::address_of(pool_signer), 
                fungible_asset::zero(metadata_x), 
                fungible_asset::extract(&mut asset_y, fees_y)
            );
            // Dao deposit
            dao::deposit(
                &signer::address_of(pool_signer), 
                fungible_asset::zero(metadata_x), 
                fungible_asset::extract(&mut asset_y, dao_fees_y)
            );
            // User assets
            fungible_asset::deposit(pool.y_store, asset_y);
            fungible_asset::destroy_zero(asset_x);
            (
                fungible_asset::withdraw(pool_signer, pool.x_store, out),
                fungible_asset::zero(metadata_y)
            )
        } else {
             // Treasury deposit
            treasury::deposit(
                &signer::address_of(pool_signer), 
                fungible_asset::extract(&mut asset_x, fees_x),
                fungible_asset::zero(metadata_y), 
            );
            // Dao deposit
            dao::deposit(
                &signer::address_of(pool_signer), 
                fungible_asset::extract(&mut asset_x, dao_fees_x),
                fungible_asset::zero(metadata_y), 
            );
            // User assets
            fungible_asset::deposit(pool.x_store, asset_x);
            fungible_asset::destroy_zero(asset_y);
            (
                fungible_asset::zero(metadata_x),
                fungible_asset::withdraw(pool_signer, pool.y_store, out),
            )
        };
        event::emit(swap_inner_event);
        (asset_out_x, asset_out_y)
    }

        fun get_amounts(bin: &Bin, fee_params: &FeeParams, bin_step: u32, active_bin_id: u32, swap_for_x: bool, amount_in: u64): (u64, u64, u64, u64) {
            let price = bin_math::get_price_from_bin_id_fp64(active_bin_id, bin_step);
            // Tells how much in for all reserves out
            let (max_out, max_in) = if(swap_for_x) {
                let reserves_x = bin.reserves_x;
                (reserves_x, fp64_math::mul_fp64_to_u64_round_up(reserves_x, price))
            } else {
                let reserves_y = bin.reserves_y;
                (reserves_y, fp64_math::div_fp64_to_u64_round_up(reserves_y, price))
            };

            let fee_percent = fee_config::get_total_fee(fee_params);
            let fee_amount = fee_config::get_fee_amount(max_in, fee_percent);
            let max_in_with_fee = max_in + fee_amount; 
            let (amount_out, fee_in) = if(amount_in >= max_in_with_fee) {
                amount_in = max_in_with_fee;
                (max_out, fee_amount)
            } else {
                let fee_amount = fee_config::get_fee_amount_from(amount_in, fee_percent);
                let out = if(!swap_for_x) {
                    ((((amount_in - fee_amount) as u128) * price >> 64) as u64)
                } else {
                    (((((amount_in - fee_amount) as u128) << 64) / price) as u64)
                };
                if(out > max_out) {
                    out = max_out;
                };
                (out, fee_amount)
            };
            if(!swap_for_x) {
                return (amount_in, amount_out, fee_in, 0)
            };
            (amount_in, amount_out, 0, fee_in)
        }

    public(friend) fun swap_y_for_x(pool_obj: Object<Pool>, asset: FungibleAsset): FungibleAsset acquires Pool {
        let amount_y= fungible_asset::amount(&asset);
        assert!(amount_y > 0, EZERO_INPUT_AMOUNT);
        let pool_addr = object::object_address(&pool_obj);
        let pool = borrow_global_mut<Pool>(
            pool_addr
        );
        let token_x = fungible_asset::store_metadata(pool.x_store);
        let (asset_x, asset_y) = swap_inner(pool, fungible_asset::zero(token_x), asset, true);
        fungible_asset::destroy_zero(asset_y);
        event::emit(SwapEvent {
            pool_addr: object::object_address(&pool_obj),
            x_addr: object::object_address(
                &fungible_asset::store_metadata(pool.x_store)
            ),
            y_addr: object::object_address(
                &fungible_asset::store_metadata(pool.y_store)
            ),
            bin_step: pool.bin_step,
            x_in: 0,
            x_out: fungible_asset::amount(&asset_x),
            y_in: amount_y,
            y_out: 0,
            y_for_x: true,
            active_bin_id: pool.active_bin_id,
            reserves_x: fungible_asset::balance(pool.x_store),
            reserves_y: fungible_asset::balance(pool.y_store),
            ts: timestamp::now_seconds()
        });
        asset_x
    }


    // =================== View Functions ===================
    #[view]
    public fun active_bin_id(pool_obj: Object<Pool>): u32 acquires Pool {
        let pool = borrow_global<Pool>(
            object::object_address(&pool_obj)
        );
        pool.active_bin_id
    }

    #[view]
    public fun pool_assets(pool_obj: Object<Pool>): (Object<Metadata>, Object<Metadata>) acquires Pool {
        let pool = borrow_global<Pool>(
            object::object_address(&pool_obj)
        );
        (fungible_asset::store_metadata(pool.x_store),fungible_asset::store_metadata(pool.y_store))
    }

    #[view]
    public fun pool_size(pool_obj: Object<Pool>): (u64, u64) acquires Pool {
        let pool = borrow_global<Pool>(
            object::object_address(&pool_obj)
        );
        (fungible_asset::balance(pool.x_store), fungible_asset::balance(pool.y_store))
    }

    #[view]
    public fun pool_object(pool_addr: address): Object<Pool> {
        assert!(exists<Pool>(pool_addr), EPOOL_NOT_FOUND);
        object::address_to_object<Pool>(pool_addr)
    }

    #[view]
    public fun get_bins(pool_obj: Object<Pool>, bin_ids: vector<u32>): (vector<u64>, vector<u64>, vector<u128>, vector<u128>, vector<u128>) acquires Pool {
        let pool = borrow_global<Pool>(
            object::object_address(&pool_obj)
        );
        let reserves_x = vector::empty<u64>();
        let reserves_y = vector::empty<u64>();
        let liquidity_gross = vector::empty<u128>();
        let fee_growth_x = vector::empty<u128>();
        let fee_growth_y = vector::empty<u128>();
        vector::for_each(bin_ids, |id| {
            if(table::contains(&pool.bins, id)) {
                let bin = table::borrow(&pool.bins, id);
                vector::push_back(&mut reserves_x, bin.reserves_x);
                vector::push_back(&mut reserves_y, bin.reserves_y);
                vector::push_back(&mut liquidity_gross, bin.liquidity_gross);
                vector::push_back(&mut fee_growth_x, bin.fee_growth_x);
                vector::push_back(&mut fee_growth_y, bin.fee_growth_y);
            } else {
                vector::push_back(&mut reserves_x, 0);
                vector::push_back(&mut reserves_y, 0);
                vector::push_back(&mut liquidity_gross, 0);
                vector::push_back(&mut fee_growth_x, 0);
                vector::push_back(&mut fee_growth_y, 0);
            };
        });
        (reserves_x, reserves_y, liquidity_gross, fee_growth_x, fee_growth_y)
    }

    #[test_only]
    friend sapi_swap::swap_test;

}