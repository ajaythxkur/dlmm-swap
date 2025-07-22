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
0x918102bb6650e6c0f5f7e7c5200eb1031b61ed488132a76e5644f632c52a69d7
```

```sh
aptos move upgrade-object --address-name sapi_swap --object-address 0x918102bb6650e6c0f5f7e7c5200eb1031b61ed488132a76e5644f632c52a69d7 --named-addresses owner=0xc21eef93e0188165bc9f303e7f8b7f24064db5e6981d1cd092ee4a4b84ac38af --included-artifacts none
```