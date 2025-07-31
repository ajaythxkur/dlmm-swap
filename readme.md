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
0x9cf81b4ce1bb7711ac284583fa07c9f17d3abc2c76c0cb0b6a6c6a34dbb2b83c
```

```sh
aptos move upgrade-object --address-name sapi_swap --object-address 0x9cf81b4ce1bb7711ac284583fa07c9f17d3abc2c76c0cb0b6a6c6a34dbb2b83c --named-addresses owner=0xc21eef93e0188165bc9f303e7f8b7f24064db5e6981d1cd092ee4a4b84ac38af --included-artifacts none
```