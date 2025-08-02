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
aptos move deploy-object --address-name sapi_swap --named-addresses owner=0xc21eef93e0188165bc9f303e7f8b7f24064db5e6981d1cd092ee4a4b84ac38af --included-artifacts none
```

```sh
0xb8d190a8a5219172ebd476c5ce3b8085e6765878aeb9d29d9fae358fc8ccfb1f
```

```sh
aptos move upgrade-object --address-name sapi_swap --object-address 0xb8d190a8a5219172ebd476c5ce3b8085e6765878aeb9d29d9fae358fc8ccfb1f --named-addresses owner=0xc21eef93e0188165bc9f303e7f8b7f24064db5e6981d1cd092ee4a4b84ac38af --included-artifacts none
```