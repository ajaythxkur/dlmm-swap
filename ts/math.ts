// import Decimal from "decimal.js";

// const BASIS_POINT_MAX = 10000;
// const zeroBinId = 1 << 23;
// export function getPriceFromBinId(binId:number, binStepBps: number) {
//     const binStep = new Decimal(binStepBps).div(10000);
//     return Decimal.pow(new Decimal(1).add(binStep), new Decimal(binId).sub(zeroBinId));
// }

// export function getBinIdFromPrice(price: string | number, binStep: number, min: boolean) {
//     const binStepDecimal = new Decimal(binStep).div(BASIS_POINT_MAX);
//     const logBase = new Decimal(1).add(binStepDecimal);

//     const distance = new Decimal(price)
//         .ln()
//         .div(logBase.ln()); // <-- FIXED: use ln for both

//     const rawBinId = new Decimal(zeroBinId).add(distance);
//     return min ? Math.floor(rawBinId.toNumber()) : Math.ceil(rawBinId.toNumber());
// }

// export function getPricePerOctas(
//     tokenXDecimal: number,
//     tokenYDecimal: number,
//     price: number
// ): string {
// return new Decimal(price)
//     .mul(new Decimal(10 ** (tokenYDecimal - tokenXDecimal)))
//     .toString();
// }

// function fromPricePerLamport(pricePerLamport: number, tokenXDecimal: number, tokenYDecimal: number): string {
//     return new Decimal(pricePerLamport)
//       .div(
//         new Decimal(
//           10 ** (tokenYDecimal - tokenXDecimal)
//         )
//       )
//       .toString();
//   }


//   const binId = getBinIdFromPrice(100, 2, false);
//   const price = getPriceFromBinId(binId, 2)
//   console.log({ binId, price, actual: fromPricePerLamport(price.toNumber(), 6, 8) })

function getIdFromPrice(price: number, binStep: number): number {
  return Math.trunc(Math.log(price) / Math.log(1 + binStep / 10_000)) + 8388608;
}

const price = 1 * Math.pow(10, (8 -6));
const id = getIdFromPrice(price, 100)
console.log({id})