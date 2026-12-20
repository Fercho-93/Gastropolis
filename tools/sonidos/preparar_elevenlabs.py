"""Prepara para el juego los sonidos generados con ElevenLabs.

Uso: python3 tools/sonidos/preparar_elevenlabs.py <carpeta con los .mp3>
Cada .mp3 se llama como el .ogg final (musica_servicio.mp3 -> musica_servicio.ogg).
- Música: se quita el final que se apaga y se funde el final con el principio (4 s)
  para que el bucle no tenga corte.
- Ambientes: ya vienen en bucle; solo se igualan, bajos.
- Efectos: se quita el silencio del principio (que suenen al instante) y se igualan.
Necesita numpy y ffmpeg con libvorbis.
"""
import subprocess, numpy as np, sys, os, tempfile
TMP = tempfile.mkdtemp()
SRC = sys.argv[1] if len(sys.argv) > 1 else "descargas"  # carpeta con los .mp3 de ElevenLabs
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "audio", "sonidos")
SR=44100
def load(n):
    raw=subprocess.run(["ffmpeg","-v","error","-i",f"{SRC}/{n}.mp3","-ac","2","-ar",str(SR),"-f","f32le","-"],capture_output=True,check=True).stdout
    return np.frombuffer(raw,np.float32).reshape(-1,2).copy()
def lufs_gain(a,target):
    # aproximación con RMS ponderado simple (sin filtro K): suficiente para igualar entre sí
    r=np.sqrt(np.mean(a**2))+1e-9
    return 10**((target-20*np.log10(r))/20)
def save(n,a,q):
    p=np.max(np.abs(a))
    if p>0.89: a=a*0.89/p
    tmp=os.path.join(TMP, f"{n}.wav")
    subprocess.run(["ffmpeg","-v","error","-y","-f","f32le","-ar",str(SR),"-ac","2","-i","-",tmp],input=a.astype(np.float32).tobytes(),check=True)
    subprocess.run(["ffmpeg","-v","error","-y","-i",tmp,"-c:a","libvorbis","-q:a",str(q),f"{OUT}/{n}.ogg"],check=True)
def loop(a,cut_end_s,xf_s):
    L=len(a)-int(cut_end_s*SR); C=int(xf_s*SR)
    a=a[:L]
    t=np.linspace(0,np.pi/2,C)[:,None]
    y=a[C:].copy()
    y[-C:]=a[L-C:L]*np.cos(t)+a[:C]*np.sin(t)
    return y
def trim_start(a,thr=0.01):
    idx=np.argmax(np.max(np.abs(a),axis=1)>thr)
    a=a[max(0,idx-int(0.003*SR)):]
    n=min(len(a),int(0.04*SR)); a[-n:]*=np.linspace(1,0,n)[:,None]  # final sin chasquido
    return a
# música: bucle sin corte, nivel suave
for n,cut in [("musica_planificar",0.3),("musica_servicio",5.0)]:
    a=loop(load(n),cut,4.0); save(n,a*lufs_gain(a,-20),4)
# ambientes: el modelo ya los hace en bucle; los igualamos bajos
for n,t in [("ambiente_sala",-30),("ambiente_cocina",-33),("ambiente_calle",-36)]:
    a=load(n); save(n,a*lufs_gain(a,t),2)
for n,t in [("clic",-24),("colocar",-21),("quitar",-23),("error",-23),("cobro",-21),("puerta",-22),("plato_listo",-21),("plato_roto",-21),("quemado",-24)]:
    a=trim_start(load(n)); save(n,a*lufs_gain(a,t),4)
print("ok")
