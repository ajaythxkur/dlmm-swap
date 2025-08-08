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
aptos move deploy-object --profile testnet --address-name sapi_swap --named-addresses owner=0x2c7228cf1362447b9eb2f7bc358581d134957f29a1f8177b73ae0a35de9901c5 --included-artifacts none
```

```sh
dev - 0xb8d190a8a5219172ebd476c5ce3b8085e6765878aeb9d29d9fae358fc8ccfb1f
testnet - 0x01d4a18312776aabcb78dc7b3a446c07f7f91c3e93e6727ae4eb8fe6d9a80f4d
```

```sh
aptos move upgrade-object --address-name sapi_swap --object-address 0x01d4a18312776aabcb78dc7b3a446c07f7f91c3e93e6727ae4eb8fe6d9a80f4d --named-addresses owner=0x2c7228cf1362447b9eb2f7bc358581d134957f29a1f8177b73ae0a35de9901c5 --included-artifacts none --profile testnet
```