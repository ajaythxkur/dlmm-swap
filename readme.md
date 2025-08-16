```sh
aptos move publish --named-addresses sapi_swap=default,owner=0xc21eef93e0188165bc9f303e7f8b7f24064db5e6981d1cd092ee4a4b84ac38af --included-artifacts none
```

```sh
8388608
```

```sh
aptos move compile --named-addresses sapi_swap=default
```

```sh
aptos move deploy-object --profile beta --address-name sapi_swap --named-addresses owner=6590ea27e37faa109c58bc9334502ceabe84160a84275f51e887d181bd84f83f --included-artifacts none
```

```sh
dev - 0xb8d190a8a5219172ebd476c5ce3b8085e6765878aeb9d29d9fae358fc8ccfb1f
testnet - 0x01d4a18312776aabcb78dc7b3a446c07f7f91c3e93e6727ae4eb8fe6d9a80f4d
strong - 0xdb735801ae6c90d2e6b330092720eb2bb70c3cc2f4333d8328363d00f32af011
beta - 0x2df8661f20dd7318c6d929958640a589368212534c6e208efb5632a91dd9e2fd
```

```sh
aptos move upgrade-object --address-name sapi_swap --object-address 0x2df8661f20dd7318c6d929958640a589368212534c6e208efb5632a91dd9e2fd --named-addresses owner=0x6590ea27e37faa109c58bc9334502ceabe84160a84275f51e887d181bd84f83f --included-artifacts none --profile beta
```
