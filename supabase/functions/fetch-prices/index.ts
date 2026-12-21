// 아직 쓰지 않는다. 연결 확인(2026-12-21)이 끝나 닫아 두었고, 가격표를 만들 때 진짜 기능으로 바꾼다
Deno.serve(() => Response.json({ error: 'not ready' }, { status: 503 }));
