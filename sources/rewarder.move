module sapi_swap::rewarder {
    use std::vector;

    friend sapi_swap::pool;

    struct RewarderManager has store {
        rewarders: vector<Rewarder>,
        last_update_time: u64,
        pause: bool
    }

    struct Rewarder has store {
        
    }

    public(friend) fun create_rewarder_manager(): RewarderManager {
        RewarderManager {
            rewarders: vector::empty(),
            last_update_time: 0,
            pause: false
        }
    }
}