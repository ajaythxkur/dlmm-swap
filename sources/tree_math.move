module sapi_swap::tree_math {
    use std::table::{Self, Table};
    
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
}