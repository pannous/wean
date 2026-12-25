import subprocess,time,resource,os
F=["wasmtime","run","-W","threads=y,shared-memory=y,memory64=y","--invoke","run"]
base={}
for title,depth,times in (("in cache",10,200000),("8M objects",22,25),("build only",23,1)):
    rows={n:[] for n in("narrow","wide","packed")}
    for _ in range(5):
        for n in rows:
            a=resource.getrusage(resource.RUSAGE_CHILDREN).ru_utime+resource.getrusage(resource.RUSAGE_CHILDREN).ru_stime
            r=subprocess.run(F+[n+".wat",str(depth),str(times)],capture_output=True,text=True); assert r.returncode==0,r.stderr
            u=resource.getrusage(resource.RUSAGE_CHILDREN); rows[n].append(u.ru_utime+u.ru_stime-a)
    m={n:min(v) for n,v in rows.items()}
    print(title,{n:(round(v,2),round(v/m["narrow"],2)) for n,v in m.items()},flush=True)
