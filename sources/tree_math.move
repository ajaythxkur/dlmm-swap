module sapi_swap::tree_math {
    use std::table::{Self, Table};
    use std::option::{Self, Option};
    use sapi_swap::bit_math;

    struct BinsTree has store, key {
        root: u256,
        layer_1: Table<u8, u256>,
        layer_2: Table<u16, u256>
    }

    const MAX_U256: u256 = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF;
    const MAX_U16: u16 = 65535;

    public fun contains(tree: &BinsTree, bin_id: u32): bool {
        let default = 0;
        *table::borrow_with_default(&tree.layer_2, ((bin_id >> 8) as u16), &default) & 1 << ((bin_id & 255) as u8) != 0
    }

    public fun create_tree(): BinsTree {
        BinsTree {
            root: 0,
            layer_1: table::new(),
            layer_2: table::new(),
        }
    }

    public fun add_to_tree(bins_tree: &mut BinsTree, bin_id: u32) {
        let key2 = ((bin_id >> 8) as u16);
        let key1 = ((bin_id >> 16) as u8);
        let layer2 = table::borrow_mut_with_default(&mut bins_tree.layer_2, key2, 0);
        let layer1 = table::borrow_mut_with_default(&mut bins_tree.layer_1, key1, 0);
        let root = &mut bins_tree.root;
        *layer2 = *layer2 | 1 << ((bin_id & 255) as u8);
        *layer1 = *layer1 | 1 << ((key2 & 255) as u8);
        *root = *root | 1 << key1;
    }

    public fun remove_from_tree(bins_tree: &mut BinsTree, bin_id: u32) {
        let key2 = ((bin_id >> 8) as u16);
        let layer2 = table::borrow_mut_with_default(&mut bins_tree.layer_2, key2, 0);
        let newlayer2 = *layer2 & (MAX_U256 ^ 1 << ((bin_id & 255) as u8));
        if(*layer2 != newlayer2) {
            *layer2 = newlayer2;
            if(newlayer2 == 0) {
                let key1 = ((key2 >> 16) as u8);
                let layer1 = table::borrow_mut_with_default(&mut bins_tree.layer_1, key1, 0);
                let newlayer1 = *layer1 & (MAX_U256 ^ 1 << ((key2 & 255) as u8));
                *layer1 = newlayer1;
                if(newlayer1 == 0) {
                    bins_tree.root = bins_tree.root &  (MAX_U256 ^ 1 << key1);
                }
            }
        }
    }

    public fun find_first_bin(bins_tree: &BinsTree, bin_id: u32, swap_for_y: bool): Option<u32> {
        let key2 = ((bin_id >> 8) as u16);
        let bit = ((bin_id & 255) as u8);

        if((swap_for_y && bit != 0) || (!swap_for_y && bit != 255)) {
            let default = 0;
            let closest_bit = bit_math::closest_non_zero_bit(
                *table::borrow_with_default(&bins_tree.layer_2, key2, &default),
                bit,
                swap_for_y
            );
            if(closest_bit != MAX_U16) {
               return  option::some(((key2 as u32) << 8) + ((closest_bit as u8) as u32))
            }
        };
        let key1 = ((key2 >> 8) as u8);
        let bit = ((key2 & 255) as u8);
        if((swap_for_y && bit != 0) || (!swap_for_y && bit != 255)) {
            let default = 0;
            let closest_bit = bit_math::closest_non_zero_bit(
                *table::borrow_with_default(&bins_tree.layer_1, key1, &default),
                bit,
                swap_for_y
            );
            if(closest_bit != MAX_U16) {
                let key2 = ((key1 as u16) << 8) + ((closest_bit as u8) as u16);
                let default = 0;
                return option::some(
                    ((key2 as u32) << 8) +
                    (bit_math::significant_bit(
                        *table::borrow_with_default(&bins_tree.layer_2, key2, &default),
                        swap_for_y
                    ) as u32)
                )
            };
        };
        let closest_bit = bit_math::closest_non_zero_bit(bins_tree.root, key1, swap_for_y);
        if (closest_bit == 65535) {
            return option::none()
        };
        let key1 = (closest_bit as u8);
        let default = 0;
        let key2 = ((key1 as u16) << 8) + (bit_math::significant_bit(
            *table::borrow_with_default(&bins_tree.layer_1, key1, &default),
            swap_for_y
        ) as u16);
        option::some(
            ((key2 as u32) << 8) +
            (bit_math::significant_bit(
                *table::borrow_with_default(&bins_tree.layer_2, key2, &default),
                swap_for_y
            ) as u32)
        )
    }

    #[test_only]
    struct Store has key {
        tree: BinsTree
    }

    #[test(dev=@0x111)]
    public fun test(dev: &signer) {
        let store = Store { tree: create_tree() };
        add_to_tree(&mut store.tree, 8388608);
        add_to_tree(&mut store.tree, 8388607);
        add_to_tree(&mut store.tree, 8388606);
        add_to_tree(&mut store.tree, 8388605);
        add_to_tree(&mut store.tree, 8456839);
        add_to_tree(&mut store.tree, 8456838);
        add_to_tree(&mut store.tree, 8456840);
        add_to_tree(&mut store.tree, 16777215);
        add_to_tree(&mut store.tree, 16777214);
        add_to_tree(&mut store.tree, 16777213);
        let bin = find_first_bin(&store.tree, 8456838, false);
        // std::debug::print(&bin);

        // let bin = find_first_bin(&store.tree, 8388605, false);
        // std::debug::print(&bin);
        move_to(dev, store);
    } 
}