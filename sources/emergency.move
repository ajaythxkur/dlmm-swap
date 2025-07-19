module sapi_swap::emergency {
    use std::signer;
    friend sapi_swap::pool;

    const ENOT_OWNER: u64 = 0;
    const ENOT_INITIALIZED: u64 = 1;
    const EPAUSED: u64 = 2;
    const EALREADY_PAUSED: u64 = 3;
    const EALREADY_RESUMED: u64 = 4;

    struct Emergency has key {
        paused: bool
    }

    public(friend) fun initialize(account: &signer) {
        assert!(signer::address_of(account) == @owner, ENOT_OWNER);
        move_to(account, Emergency{ paused: false })
    }

    public fun assert_is_emergency() acquires Emergency {
        assert!(exists<Emergency>(@owner), ENOT_INITIALIZED);
        let emergency = borrow_global<Emergency>(@owner);
        assert!(emergency.paused == false, EPAUSED);
    }

    public entry fun pause(account: &signer) acquires Emergency {
        assert!(signer::address_of(account) == @owner, ENOT_OWNER);
        assert!(exists<Emergency>(@owner), ENOT_INITIALIZED);
        let emergency = borrow_global_mut<Emergency>(@owner);
        assert!(emergency.paused == false, EALREADY_PAUSED);
        emergency.paused = true;
    }

    public entry fun resume(account: &signer) acquires Emergency {
        assert!(signer::address_of(account) == @owner, ENOT_OWNER);
        assert!(exists<Emergency>(@owner), ENOT_INITIALIZED);
        let emergency = borrow_global_mut<Emergency>(@owner);
        assert!(emergency.paused == true, EALREADY_RESUMED);
        emergency.paused = false;
    }
}