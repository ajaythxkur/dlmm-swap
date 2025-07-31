module sapi_swap::tree_math {
    use std::table::{Self, Table};
    use std::option::{Self, Option};
    use sapi_swap::bit_math;
    
    const MAX_U256: u256 = (1 << 255) - 1;
    const MAX_U16: u16 = 0xFFFF;

    struct BinsTree has store {
        root: u256,
        layer_1: Table<u8, u256>,
        layer_2: Table<u16, u256>
    }

    public fun create_tree(): BinsTree {
        BinsTree {
            root: 0,
            layer_1: table::new(),
            layer_2: table::new(),
        }
    }

    public fun add_to_tree(bins_tree: &mut BinsTree, bin_id: u32) {
        let layer_2_id = ((bin_id >> 8) as u16);
        let layer_1_id = ((bin_id >> 16) as u8);
        let layer_2_word = table::borrow_mut_with_default(&mut bins_tree.layer_2, layer_2_id, 0);
        let layer_1_word = table::borrow_mut_with_default(&mut bins_tree.layer_1, layer_1_id, 0);
        let root_word = &mut bins_tree.root;
        *layer_2_word = *layer_2_word | 1 << ((bin_id & 255) as u8);
        *layer_1_word = *layer_1_word | 1 << ((layer_2_id & 255) as u8);
        *root_word = *root_word | 1 << layer_1_id;
    }

    public fun remove_from_tree(bins_tree: &mut BinsTree, bin_id: u32) {
        let layer_2_id = ((bin_id >> 8) as u16);
        let layer_2_word = table::borrow_mut_with_default(&mut bins_tree.layer_2, layer_2_id, 0);
        let original_word = *layer_2_word;
        let updated_word = original_word & (MAX_U256 ^ 1 << ((bin_id & 255) as u8));
        if(updated_word == original_word) {
            *layer_2_word = updated_word;
            if(updated_word == 0) {
                let layer_1_id = ((layer_2_id >> 8) as u8);
                let layer_1_word = table::borrow_mut_with_default(&mut bins_tree.layer_1, layer_1_id, 0);
                let updated_layer_1_word = *layer_1_word & (MAX_U256 ^ 1 << ((layer_2_id & 255) as u8));
                *layer_1_word = updated_layer_1_word;
                if(updated_layer_1_word == 0) {
                    bins_tree.root = bins_tree.root & (MAX_U256 ^ 1 << layer_1_id);
                }
            }
        }
    }

    public fun contains(bins_tree: &BinsTree, bin_id: u32): bool {
        let default = 0;
        *table::borrow_with_default(&bins_tree.layer_2, ((bin_id >> 8) as u16), &default) & 1 << ((bin_id & 255) as u8) != 0
    }


    public fun find_first_bin(tree: &BinsTree, start_bin_id: u32, search_right: bool): Option<u32> {
        let layer_2_id = ((start_bin_id >> 8) as u16);
        let bit_offset = ((start_bin_id & 255) as u8);
        if(search_right && bit_offset != 0 || !search_right && bit_offset != 255) {
            let default_u256 = 0;
            let bit_in_layer2 = bit_math::closest_non_zero_bit(
                *table::borrow_with_default(&tree.layer_2, layer_2_id, &default_u256),
                bit_offset,
                search_right
            );
            if(bit_in_layer2 != MAX_U16) {
                return option::some(((layer_2_id as u32) << 8) + ((bit_in_layer2 as u8) as u32))
            };
        };
        let layer_1_id = ((layer_2_id >> 8) as u8);
        let layer_1_offset = ((layer_2_id & 255) as u8);
        if(search_right && layer_1_offset != 0 || !search_right && layer_1_offset != 255) {
            let default_u256 = 0;
            let bit_in_layer1 = bit_math::closest_non_zero_bit(
                 *table::borrow_with_default(&tree.layer_1, layer_1_id, &default_u256),
                layer_1_offset,
                search_right
            );
            if(bit_in_layer1 != MAX_U16) {
                let new_layer_2_id = ((layer_1_id as u16) << 8) + ((bit_in_layer1) as u16);
                let default_u256 = 0;
                return option::some(((new_layer_2_id as u32) << 8) + (bit_math::significant_bit(*table::borrow_with_default(&tree.layer_2, new_layer_2_id, &default_u256), search_right) as u32))
            };
        };
        let bit_in_root = bit_math::closest_non_zero_bit(tree.root, layer_1_id, search_right);
        if(bit_in_root == MAX_U16) {
            return option::none()
        };
        let root_index = (bit_in_root as u8);
        let default_u256 = 0;
        let layer_2_from_root = ((root_index as u16) << 8) + (bit_math::significant_bit(*table::borrow_with_default(&tree.layer_1, root_index, &default_u256), search_right) as u16);
        option::some(((layer_2_from_root as u32) << 8) + (bit_math::significant_bit(*table::borrow_with_default(&tree.layer_2, layer_2_from_root, &default_u256), search_right) as u32))
    }

    #[test_only]
    struct Storer has key { tree: BinsTree }

    #[test(x=@123)]
    public fun tree_test(x: &signer) {
        let bin_id = 8989899;
        let tree = create_tree();
        add_to_tree(&mut tree, bin_id);
        assert!(contains(&tree, bin_id), 0);
        let storer = Storer { tree };
        move_to(x, storer);
    }
}