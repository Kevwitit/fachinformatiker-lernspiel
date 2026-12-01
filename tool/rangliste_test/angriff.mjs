// Sicherheitstests: normale Nutzung + Angriffe
const list = (await import('./netlify/functions/rangliste-liste.mts')).default;
const start = (await import('./netlify/functions/rangliste-start.mts')).default;
const submit = (await import('./netlify/functions/rangliste-eintrag.mts')).default;
const { _peek } = await import('@netlify/blobs');
const H = {'content-type':'application/json'};
const post = (fn, path, b, extra={}) => fn(new Request('https://x'+path,{method:'POST',headers:{...H,...extra},body:typeof b==='string'?b:JSON.stringify(b)}));
const A='a'.repeat(32), B='b'.repeat(32), C='c'.repeat(32);
let fails=0; const check=(name, cond, info='')=>{ console.log((cond?'OK  ':'FAIL')+' '+name+(info?'  '+info:'')); if(!cond) fails++; };
// Uhr manipulierbar machen
let clock = 1_000_000_000_000; Date.now = () => clock;

// 1) Normaler Lauf: 120 s, 2500 m, 10 richtig, 60 Münzen, Score 9000
let t = await (await post(start,'/api/leaderboard/start',{id:A,mode:'ap1'})).json();
check('Ticket erhalten', typeof t.ticket==='string' && t.ticket.length===48);
clock += 123_000;
let r = await post(submit,'/api/leaderboard/submit',{id:A,name:'TurboByte',ticket:t.ticket,score:9000,mode:'ap1',stats:{distance:2500,correct:10,wrong:2,coins:60}});
let j = await r.json(); check('Echter Lauf wird angenommen', r.status===200 && j.me?.rank===1, JSON.stringify(j));

// 2) Replay desselben Tickets
r = await post(submit,'/api/leaderboard/submit',{id:A,name:'TurboByte',ticket:t.ticket,score:99999,mode:'ap1',stats:{distance:2500,correct:10,wrong:2,coins:60}});
check('Replay abgelehnt', r.status===403);

// 3) Ohne Ticket / falsches Ticket
r = await post(submit,'/api/leaderboard/submit',{id:B,name:'Hacker1',score:500000,mode:'mix',stats:{distance:1,correct:1,wrong:0,coins:0}});
check('Ohne Ticket abgelehnt', r.status===403);
t = await (await post(start,'/api/leaderboard/start',{id:B,mode:'mix'})).json(); clock += 60_000;
r = await post(submit,'/api/leaderboard/submit',{id:B,name:'Hacker1',ticket:'f'.repeat(48),score:500,mode:'mix',stats:{distance:100,correct:0,wrong:0,coins:0}});
check('Falsches Ticket abgelehnt (und echtes verbrannt)', r.status===403);

// 4) Ticket holen und sofort Riesen-Score
t = await (await post(start,'/api/leaderboard/start',{id:B,mode:'mix'})).json(); clock += 15_000;
r = await post(submit,'/api/leaderboard/submit',{id:B,name:'Hacker1',ticket:t.ticket,score:400000,mode:'mix',stats:{distance:300,correct:2,wrong:0,coins:20}});
check('Zu hoher Score für 15 s abgelehnt', r.status===422, (await r.json()).error);

// 5) Erfundene Strecke
t = await (await post(start,'/api/leaderboard/start',{id:B,mode:'mix'})).json(); clock += 60_000;
r = await post(submit,'/api/leaderboard/submit',{id:B,name:'Hacker1',ticket:t.ticket,score:100000,mode:'mix',stats:{distance:30000,correct:5,wrong:0,coins:10}});
check('Unmögliche Strecke abgelehnt', r.status===422, (await r.json()).error);

// 6) Zu viele Antworten
t = await (await post(start,'/api/leaderboard/start',{id:B,mode:'mix'})).json(); clock += 60_000;
r = await post(submit,'/api/leaderboard/submit',{id:B,name:'Hacker1',ticket:t.ticket,score:60000,mode:'mix',stats:{distance:1800,correct:40,wrong:0,coins:10}});
check('Zu viele Antworten abgelehnt', r.status===422, (await r.json()).error);

// 7) Ticket ewig liegen lassen (2 Stunden)
t = await (await post(start,'/api/leaderboard/start',{id:B,mode:'mix'})).json(); clock += 2*3600_000;
r = await post(submit,'/api/leaderboard/submit',{id:B,name:'Hacker1',ticket:t.ticket,score:900000,mode:'mix',stats:{distance:80000,correct:500,wrong:0,coins:5000}});
check('Abgelaufenes Ticket abgelehnt', r.status===403);

// 8) Modus tauschen
t = await (await post(start,'/api/leaderboard/start',{id:B,mode:'rechnen'})).json(); clock += 60_000;
r = await post(submit,'/api/leaderboard/submit',{id:B,name:'Hacker1',ticket:t.ticket,score:100,mode:'ap1',stats:{distance:100,correct:0,wrong:0,coins:0}});
check('Modus-Tausch abgelehnt', r.status===400);

// 9) Namen klauen / imitieren
r = await post(submit,'/api/leaderboard/submit',{id:C,name:'turbo byte',rename:true});
check('Fremder Name (andere Schreibweise) abgelehnt', r.status===409);
r = await post(submit,'/api/leaderboard/submit',{id:C,name:'F1ck3r',rename:true});
check('Beleidigung abgelehnt', r.status===422);
r = await post(submit,'/api/leaderboard/submit',{id:C,name:'<img src=x>',rename:true});
check('HTML/Script im Namen abgelehnt', r.status===422);

// 10) Kaputte / riesige Eingaben
r = await post(submit,'/api/leaderboard/submit','x'.repeat(5000)); check('Riesige Anfrage abgelehnt', r.status===413);
r = await post(submit,'/api/leaderboard/submit','{kaputt'); check('Kaputtes JSON abgelehnt', r.status===400);
r = await post(submit,'/api/leaderboard/submit','[1,2]'); check('Array statt Objekt abgelehnt', r.status===400);
r = await post(submit,'/api/leaderboard/submit',{id:'../../etc',name:'Ok'}); check('Ungültige ID abgelehnt', r.status===400);
t = await (await post(start,'/api/leaderboard/start',{id:B,mode:'mix'})).json(); clock += 60_000;
r = await post(submit,'/api/leaderboard/submit',{id:B,name:'Hacker1',ticket:t.ticket,score:1.5e9,mode:'mix',stats:{distance:'1e9',correct:-1,wrong:0,coins:0}});
check('Falsche Datentypen abgelehnt', r.status===400);
r = await post(start,'/api/leaderboard/start',{id:B,mode:'mix_Netzwerk'}); check('Modus mit Themenfilter zählt nicht', r.status===400);
r = await post(start,'/api/leaderboard/start',{id:B,mode:'mix'}); r = await post(start,'/api/leaderboard/start',{id:B,mode:'mix'});
check('Ticket-Spam gebremst', r.status===429);

// 11) Fremde Webseite
r = await post(submit,'/api/leaderboard/submit',{id:C,name:'Bot',rename:true},{origin:'https://boese-seite.example'});
check('Fremde Webseite abgewiesen', r.status===403);
r = await list(new Request('https://x/api/leaderboard',{headers:{origin:'https://fachinformatiker-lernspiel.netlify.app'}}));
check('Eigene Seite darf lesen (CORS)', r.headers.get('access-control-allow-origin')==='https://fachinformatiker-lernspiel.netlify.app');
r = await list(new Request('https://x/api/leaderboard',{method:'OPTIONS',headers:{origin:'https://fachinformatiker-lernspiel.netlify.app'}}));
check('Preflight 204', r.status===204);

// 12) Öffentliche Liste verrät keine IDs
r = await list(new Request('https://x/api/leaderboard')); const txt = await r.text(); j = JSON.parse(txt);
check('Liste ohne geheime IDs', !txt.includes(A) && !txt.includes(B) && j.top[0].tag?.length===12, txt.slice(0,160));
check('Liste wird im CDN gecacht', (r.headers.get('netlify-cdn-cache-control')||'').includes('s-maxage'));
check('Nur 1 Spieler in der Liste (Angreifer nicht drin)', j.total===1);
console.log(fails? `\n${fails} FEHLER`:'\nAlle Tests bestanden');
