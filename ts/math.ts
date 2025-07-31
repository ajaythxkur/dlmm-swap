import { Aptos, AptosConfig, MoveString, NetworkToNetworkName } from "@aptos-labs/ts-sdk";
import Decimal from "decimal.js"
const MIDDLE_BIN_ID = 1 << 23;
export function getBinIdFromPrice(
    price: Decimal | number | string,
    binStepBps: number | string,
    min: boolean
) {
    const binStep = new Decimal(binStepBps).div(10000);
    const distance = Decimal.log(price).div(Decimal.log(new Decimal(1).add(binStep)));
    const rawBinId = distance.add(MIDDLE_BIN_ID);
    return min ? Decimal.ceil(rawBinId) : Decimal.floor(rawBinId)

}

const binId = getBinIdFromPrice(
    10000,
    15,
    false
);
export function getPriceFromBinId(binId: Decimal | number | string, binStepBps: number | string) {
    const binStep = new Decimal(binStepBps).div(10000);
    const rawPrice = Decimal.pow(new Decimal(1).add(binStep), new Decimal(binId).sub(MIDDLE_BIN_ID));
    // return min ? Decimal.ceil(rawPrice) : Decimal.floor(rawPrice)
    return rawPrice
}

const price = getPriceFromBinId(
    binId,
    15
)

// export function getAmountFromShares(activeBinId: number | string, binId: number | string, binStep: number | string, shares: number | string) {
//     const price = getPriceFromBinId(binId, binStep);
//     if(activeBinId < binId) {
//         return new Decimal(shares).div(price);
//     } else if(activeBinId > binId) {
//         return new Decimal(shares)
//     } else {
//         return new Decimal(0)
//     }
// }


// const amountFromShares = getAmountFromShares(binId.toString(), binId.add(1).toString(), 15, 229282)

// export function getAmountOutFromShares(xReserves: number, yReserves: number, shares: number | string, binShares: number | string) {
//     let amount_x = new Decimal(0);
//     let amount_y = new Decimal(0);
//     if(xReserves > 0) {
//         amount_x = (new Decimal(shares).mul(xReserves)).div(binShares)
//     };
//     if(yReserves > 0) {
//         amount_y = (new Decimal(shares).mul(yReserves)).div(binShares)
//     }
//     return [amount_x, amount_y]
// }
// const amountFromShares = getAmountOutFromShares(20000, 20000, 20, 20);
// console.log({ binId: binId.toString(), price: price.toString(), amountFromShares })

const aptosConfig = new AptosConfig({
    network: NetworkToNetworkName["testnet"]
})

export const aptosClient = new Aptos(aptosConfig)

const main = async () => {
    try {
        const todoListResource = await aptosClient.getTableItem({
            handle: "0x663ea54545d231f7a057d995a687e475f25f1035daaba381fb61be046f7ec3ae",
            data: {
                key: "340282366920938463463374607431768211456",
                key_type: MoveString,
                value_type: MoveString
            }
        })
        console.log(todoListResource);
        
    } catch (error) {
        console.log(error);

    }
}
main()