// Attrappe für Tests: hält die Daten nur im Speicher.
const stores = new Map();
export function getStore({name}) { if(!stores.has(name)) stores.set(name,new Map()); const m=stores.get(name);
 return { async get(k){ return m.has(k)? JSON.parse(m.get(k)) : null; }, async setJSON(k,v){ m.set(k, JSON.stringify(v)); }, async delete(k){ m.delete(k);} }; }
export function _peek(name){return stores.get(name);}
