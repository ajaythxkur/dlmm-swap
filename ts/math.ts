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
    100000000,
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

export function getAmountFromShares(activeBinId: number | string, binId: number | string, binStep: number | string, shares: number | string) {
    const price = getPriceFromBinId(binId, binStep);
    if(activeBinId < binId) {
        return new Decimal(shares).div(price);
    } else if(activeBinId > binId) {
        return new Decimal(shares)
    } else {
        return new Decimal(0)
    }
}

const amountFromShares = getAmountFromShares(binId.toString(), binId.add(1).toString(), 15, 229282)
console.log({ binId: binId.toString(), price: price.toString(), amountFromShares: amountFromShares?.toString() })