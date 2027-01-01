import test from "node:test";
import assert from "node:assert/strict";
import { evaluate, parseAAMVA } from "../src/validation.js";

function sample({birth="12312005", expiry="12312030", region="NJ", country="USA", version="10", extra="", kind="DL"} = {}) {
  const sub = kind + "DBB" + birth + "\nDBA" + expiry + "\nDAJ" + region + "\nDCG" + country + "\n" + extra + "\r";
  return "@\n\x1e\rANSI 000000" + version + "0001" + kind + "0031" + String(new TextEncoder().encode(sub).length).padStart(4,"0") + sub;
}
const today = new Date(2026, 11, 31, 12);
test("birthday and underage boundary", () => {
  assert.equal(evaluate(sample(),21,today).age,21);
  assert.equal(evaluate(sample(),21,today).status,"eligible");
  assert.equal(evaluate(sample(),21,new Date(2026,11,30,12)).status,"underage");
});
test("minimum age and expiration", () => {
  assert.equal(evaluate(sample({birth:"01012008"}),18,today).status,"eligible");
  assert.equal(evaluate(sample({expiry:"12302026"}),21,today).status,"expired");
  assert.equal(evaluate(sample({expiry:"12312026"}),21,today).status,"eligible");
});
test("leap day conservative policy", () => {
  const payload = sample({birth:"02292004"});
  assert.equal(evaluate(payload,21,new Date(2025,1,28)).status,"underage");
  assert.equal(evaluate(payload,21,new Date(2025,2,1)).status,"eligible");
});
test("reject unsupported or invalid barcode data", () => {
  for (const value of ["x",sample({country:"CAN"}),sample({version:"11"}),sample({birth:"02312005"}),sample({birth:"12312027"}),sample({expiry:"12312000"}),sample({region:"XX"}),sample({extra:"DBB01012000\n"}),sample().replace("DL0031","DL9999"),sample().slice(0,-4)]) {
    assert.equal(evaluate(value,21,today).status,"review");
  }
});
test("data minimization and ID subfile", () => {
  assert.deepEqual(Object.keys(parseAAMVA(sample({kind:"ID",extra:"DAQFAKE\nDAGFAKE\n"}))).sort(),["birth","expiration","region"]);
  assert.equal(evaluate(sample({kind:"ID"}),21,today).status,"eligible");
});
