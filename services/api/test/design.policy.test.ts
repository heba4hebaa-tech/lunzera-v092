import test from 'node:test';
import assert from 'node:assert/strict';
import { designConfigSchema } from '../src/design.policy';

const valid = {template:'gold_luxe',colors:{primary:'#D4AF37',secondary:'#8B45C5',background:'#0F0F14',text:'#F8F8F8'},customTemplates:[]};
test('accepts the Gold Luxe base theme and valid custom palettes',()=>{
  assert.equal(designConfigSchema.safeParse(valid).success,true);
  assert.equal(designConfigSchema.safeParse({...valid,customTemplates:[{id:'my-theme',name:'My Theme',template:'custom',colors:valid.colors}]}).success,true);
});
test('rejects malformed colors, unknown templates and excess custom templates',()=>{
  assert.equal(designConfigSchema.safeParse({...valid,colors:{...valid.colors,primary:'gold'}}).success,false);
  assert.equal(designConfigSchema.safeParse({...valid,template:'neon'}).success,false);
  const many=Array.from({length:21},(_,i)=>({id:`t${i}`,name:`Theme ${i}`,template:'gold_luxe',colors:valid.colors}));
  assert.equal(designConfigSchema.safeParse({...valid,customTemplates:many}).success,false);
});
test('rejects unexpected fields to prevent unvalidated theme payloads',()=>{
  assert.equal(designConfigSchema.safeParse({...valid,script:'unsafe'}).success,false);
});
