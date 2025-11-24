// ================== IMPORTS ==================
import java.io.File;
import processing.data.*;
import processing.sound.*;

// ================== RECURSOS GRÁFICOS ==================
PImage portada, menu, ready, fondo;
PImage[] h1 = new PImage[4];
PImage[] h2 = new PImage[4];

// ================== MÁQUINA DE ESTADOS ==================
// Define todas las pantallas del juego y en cuál estamos
enum Screen { PORTADA, MENU, HIST1, READY1, GAME1, HIST2, READY2, GAME2 }
Screen screen = Screen.PORTADA;
int histIndex = 0;
boolean debugBoxes = false; // muestra/oculta rectángulos de los botones (modo debug)

// ================== DEFINICIÓN DE BOTONES (x, y, w, h en porcentaje de pantalla) ==================
float[] BTN_START = {0.40, 0.70, 0.20, 0.12};

float[] BTN_TRAIN = {0.40, 0.52, 0.20, 0.12};
float[] BTN_GAME  = {0.40, 0.68, 0.20, 0.12};
float[] BTN_BACK  = {0.05, 0.90, 0.18, 0.09};
float[] BTN_EXIT  = {0.77, 0.90, 0.18, 0.09};

// Botones/zonas clicables para historias
float[][] H1_NEXT = {
  {0.84, 0.58, 0.13, 0.10},
  {0.08, 0.54, 0.13, 0.10},
  {0.84, 0.58, 0.13, 0.10},
  {0.08, 0.54, 0.13, 0.10}
};
float[][] H2_NEXT = {
  {0.84, 0.58, 0.13, 0.10},
  {0.08, 0.54, 0.13, 0.10},
  {0.84, 0.58, 0.13, 0.10},
  {0.08, 0.54, 0.13, 0.10}
};

float[][] H1_EXIT = { {0.82, 0.88, 0.14, 0.09}, {0.82, 0.88, 0.14, 0.09}, {0.82, 0.88, 0.14, 0.09}, {0.82, 0.88, 0.14, 0.09} };
float[][] H2_EXIT = { {0.82, 0.88, 0.14, 0.09}, {0.82, 0.88, 0.14, 0.09}, {0.82, 0.88, 0.14, 0.09}, {0.82, 0.88, 0.14, 0.09} };

// Botón de confirmación en pantallas READY
float[] BTN_YES = {0.42, 0.63, 0.16, 0.12};

// Botones dentro de los juegos
float[] BTN_GBACK = {0.05, 0.90, 0.18, 0.09};
float[] BTN_GNEXT = {0.77, 0.90, 0.18, 0.09};
float[] BTN_GEXIT = {0.88, 0.04, 0.10, 0.08};

// Botones de seguridad siempre activos en juegos
float[] SAFE_BACK = {0.02, 0.90, 0.18, 0.08};
float[] SAFE_EXIT = {0.86, 0.02, 0.12, 0.10};

// ================== CALIBRACIÓN DE BOTONES EN VIVO ==================
// Permite redibujar cajas con el mouse (atajos: N/X/Y/B/E)
boolean calibrating = false;
String calibTarget = "";
PVector p1 = null, p2 = null;
float[] lastEdited = null;
int lastEditedArray = -1;
int lastEditedIndex = -1;
boolean dirty = false; // marca si hay cambios pendientes a guardar

// Índice seguro para arrays de 4 imágenes
int safeIndex(int i){ return (i < 0) ? 0 : (i > 3 ? 3 : i); }

// ================== SONIDO DE FONDO GLOBAL ==================
SoundFile bgMusic;
boolean bgMuted = false;
float bgVolume = 0.35;

// ================== INTERFAZ COMÚN PARA MINIJUEGOS ==================
interface MiniGame {
  void init(int w, int h);      // recibe tamaño del lienzo
  void start();                  // reinicia estado del juego
  void update();                 // lógica por frame
  void draw();                   // dibuja por frame
  void mousePressed(int x, int y);
  void keyPressed(char k, int keyCode);
  void keyReleased(char k, int keyCode);
  boolean isFinished();          // si terminó la partida
  String  getResult();           // resultado ("win", "lose", "menu"...)
}

// Instancias de los dos juegos
MiniGame g1 = null;
MiniGame g2 = null;

// ================== HELPERS DE SONIDO (efectos) ==================
SoundFile loadSnd(String filename){
  try { return new SoundFile(this, filename); }
  catch(Exception e){ println("No se pudo cargar sonido: " + filename + " -> " + e.getMessage()); return null; }
}
void stopAllGame2Audio(){
  if (g2 instanceof MyGame2){
    ((MyGame2)g2).stopAudio();
  }
}

// ================== SETUP: INICIALIZA LA APLICACIÓN ==================
void setup() {
  // Ventana y render
  surface.setResizable(true);
  surface.setSize(1280, 720);
  surface.setLocation((displayWidth-1280)/2, (displayHeight-720)/2);
  frameRate(60);
  imageMode(CORNER);
  noSmooth();

  // Carga de imágenes (detecta extensión automáticamente)
  portada = loadAny("portada");
  menu    = loadAny("menu");
  ready   = loadAny("ready");
  fondo   = loadAny("fondo");

  h1[0]=loadAny("h11"); h1[1]=loadAny("h12"); h1[2]=loadAny("h13"); h1[3]=loadAny("h14");
  h2[0]=loadAny("h21"); h2[1]=loadAny("h22"); h2[2]=loadAny("h23"); h2[3]=loadAny("h24");

  // Carga de configuración de botones (si existe)
  loadButtonsJSON();

  // Música de fondo global en loop
  try {
    bgMusic = new SoundFile(this, "fondo.wav");
    bgMusic.loop();
    bgMusic.amp(bgVolume);
  } catch(Exception e){
    println("No se pudo iniciar música global: " + e.getMessage());
  }

  // Copia una caja de navegación para h14 desde h12 (alineación consistente)
  copyBox(H1_NEXT[1], H1_NEXT[3]);
  dirty = true;
  saveButtonsIfDirty();
}

// ================== CARGA DE IMAGEN POR CUALQUIER EXTENSIÓN ==================
PImage loadAny(String base) {
  String[] exts = { "jpg","jpeg","png","gif","JPG","JPEG","PNG","GIF" };
  for (String e : exts) {
    PImage img = loadImage(base + "." + e);
    if (img != null) return img;
  }
  // Busca en la carpeta data por nombre independientemente de la extensión
  File dir = new File(dataPath(""));
  if (dir.exists()) {
    File[] files = dir.listFiles();
    if (files != null) for (File f : files) {
      String name = f.getName();
      String stem = name.contains(".") ? name.substring(0, name.lastIndexOf('.')) : name;
      if (stem.equalsIgnoreCase(base)) {
        PImage img = loadImage(name);
        if (img != null) return img;
      }
    }
  }
  // Si no existe, crea un placeholder
  PImage dummy = createImage(1280, 720, RGB);
  dummy.loadPixels(); for (int i=0;i<dummy.pixels.length;i++) dummy.pixels[i]=color(20,20,40); dummy.updatePixels();
  return dummy;
}

// ================== ENTRAR A JUEGOS ==================
void enterGame1() {
  if (g1 == null) g1 = new MyGame1();
  g1.init(width, height);
  g1.start();
  screen = Screen.GAME1;
}
void enterGame2() {
  if (g2 == null) g2 = new MyGame2();
  g2.init(width, height);
  g2.start();
  screen = Screen.GAME2;
}

// ================== BUCLE PRINCIPAL DE DIBUJO ==================
void draw() {
  background(0);
  // Según la pantalla actual, dibuja el contenido
  switch (screen) {
    case PORTADA: image(portada, 0, 0, width, height); break;
    case MENU:    image(menu,    0, 0, width, height); break;
    case HIST1:   { int di = safeIndex(histIndex); image(h1[di], 0, 0, width, height); break; }
    case READY1:  image(ready, 0, 0, width, height); break;

    case GAME1:
      drawBackgroundCover(fondo);       // fondo cubriendo pantalla
      if (g1 != null) { g1.update(); g1.draw(); } // ciclo del juego 1
      break;

    case HIST2:   { int di = safeIndex(histIndex); image(h2[di], 0, 0, width, height); break; }
    case READY2:  image(ready, 0, 0, width, height); break;

    case GAME2:
      drawBackgroundCover(fondo);
      if (g2 != null) { g2.update(); g2.draw(); } // ciclo del juego 2
      break;
  }

  // Dibuja cajas de botones si está activo el modo debug
  if (debugBoxes) drawDebugBoxes();
}

// ================== INPUT: RATÓN ==================
void mousePressed() {
  // Modo calibración: registrar dos puntos para redefinir caja
  if (calibrating) {
    if (p1 == null) p1 = new PVector(mouseX, mouseY);
    else { p2 = new PVector(mouseX, mouseY); applyCalibration(); calibrating=false; calibTarget=""; p1=p2=null; }
    return;
  }

  // Navegación por pantallas según clics en zonas
  switch (screen) {
    case PORTADA:
      if (hit(BTN_START)) screen = Screen.MENU;
      break;

    case MENU:
      if      (hit(BTN_TRAIN)) { histIndex=0; screen=Screen.HIST1; }
      else if (hit(BTN_GAME )) { histIndex=0; screen=Screen.HIST2; }
      else if (hit(BTN_BACK )) { screen=Screen.PORTADA; }
      else if (hit(BTN_EXIT )) { exit(); }
      break;

    case HIST1: {
      int idx = safeIndex(histIndex);
      if (hit(H1_NEXT[idx])) { if (idx >= 3) screen = Screen.READY1; else histIndex = idx + 1; }
      else if (hit(H1_EXIT[idx])) { screen = Screen.MENU; }
      break;
    }

    case READY1:
      if (hit(BTN_YES)) enterGame1();
      break;

    case GAME1:
      // Zonas de salida/volver y clics del juego
      if (hitInflate(SAFE_EXIT, 0.02, 0.02) || hitInflate(BTN_GEXIT, 0.02, 0.02)) {
        exit();
      } else if (hit(SAFE_BACK) || hit(BTN_GBACK)) {
        screen = Screen.MENU;
      } else if (hit(BTN_GNEXT)) {
        exit();
      } else {
        if (g1 != null) g1.mousePressed(mouseX, mouseY);
      }
      break;

    case HIST2: {
      int idx = safeIndex(histIndex);
      if (hit(H2_NEXT[idx])) { if (idx >= 3) screen = Screen.READY2; else histIndex = idx + 1; }
      else if (hit(H2_EXIT[idx])) { screen = Screen.MENU; }
      break;
    }

    case READY2:
      if (hit(BTN_YES)) enterGame2();
      break;

    case GAME2:
      if (hitInflate(SAFE_EXIT, 0.02, 0.02) || hitInflate(BTN_GEXIT, 0.02, 0.02)) {
        stopAllGame2Audio();
        exit();
      } else if (hit(SAFE_BACK) || hit(BTN_GBACK)) {
        stopAllGame2Audio();
        screen = Screen.MENU;
      } else if (hit(BTN_GNEXT)) {
        stopAllGame2Audio();
        exit();
      } else {
        if (g2 != null) g2.mousePressed(mouseX, mouseY);
      }
      break;
  }
}

// ================== INPUT: TECLADO ==================
void keyPressed(){
  // Atajos de utilidad
  if (key=='d' || key=='D') { debugBoxes=!debugBoxes; return; }       // alterna debug
  if (key=='s' || key=='S') { saveButtonsIfDirty(); return; }         // fuerza guardado

  // Mute/unmute música global
  if (key=='m' || key=='M') {
    bgMuted = !bgMuted;
    if (bgMusic != null) {
      if (bgMuted) bgMusic.amp(0);
      else bgMusic.amp(bgVolume);
    }
  }

  // Entradas para iniciar calibración de distintas cajas según pantalla
  if (key=='n' || key=='N') {
    if (screen==Screen.HIST1) { calibTarget="NEXT_H1"; startCalibration(); }
    else if (screen==Screen.HIST2) { calibTarget="NEXT_H2"; startCalibration(); }
  }
  if (key=='x' || key=='X') {
    if (screen==Screen.HIST1) { calibTarget="EXIT_H1"; startCalibration(); }
    else if (screen==Screen.HIST2) { calibTarget="EXIT_H2"; startCalibration(); }
    else if (screen==Screen.GAME1 || screen==Screen.GAME2) { calibTarget="GEXIT"; startCalibration(); }
  }
  if (key=='y' || key=='Y') {
    if (screen==Screen.READY1 || screen==Screen.READY2) { calibTarget="YES"; startCalibration(); }
  }
  if (key=='b' || key=='B') {
    if (screen==Screen.MENU) { calibTarget="BACK_MENU"; startCalibration(); }
    else if (screen==Screen.GAME1 || screen==Screen.GAME2) { calibTarget="GBACK"; startCalibration(); }
  }
  if (key=='e' || key=='E') {
    if (screen==Screen.MENU) { calibTarget="EXIT_MENU"; startCalibration(); }
    else if (screen==Screen.GAME1 || screen==Screen.GAME2) { calibTarget="GNEXT"; startCalibration(); }
  }

  // Salida rápida desde juegos
  if (screen == Screen.GAME1 || screen == Screen.GAME2) {
    if (keyCode == ESC) { key = 0; stopAllGame2Audio(); exit(); return; }
    if (key == 'q' || key == 'Q') { stopAllGame2Audio(); exit(); }
  }

  // Propaga teclas a minijuegos
  if (screen == Screen.GAME1 && g1 != null) g1.keyPressed(key, keyCode);
  if (screen == Screen.GAME2 && g2 != null) g2.keyPressed(key, keyCode);
}
void keyReleased(){
  if (screen == Screen.GAME1 && g1 != null) g1.keyReleased(key, keyCode);
  if (screen == Screen.GAME2 && g2 != null) g2.keyReleased(key, keyCode);
}

// ================== CALIBRACIÓN DE CAJAS ==================
void startCalibration(){ calibrating=true; p1=p2=null; }
void applyCalibration() {
  // Convierte selección en pantalla a porcentajes normalizados (0..1)
  float x1=min(p1.x,p2.x), y1=min(p1.y,p2.y), x2=max(p1.x,p2.x), y2=max(p1.y,p2.y);
  float nx=x1/width, ny=y1/height, nw=(x2-x1)/width, nh=(y2-y1)/height;

  // Aplica según el objetivo seleccionado
  if (calibTarget.equals("NEXT_H1") && screen==Screen.HIST1) {
    H1_NEXT[histIndex] = new float[]{nx,ny,nw,nh}; lastEdited=H1_NEXT[histIndex]; lastEditedArray=0; lastEditedIndex=histIndex;
  } else if (calibTarget.equals("NEXT_H2") && screen==Screen.HIST2) {
    H2_NEXT[histIndex] = new float[]{nx,ny,nw,nh}; lastEdited=H2_NEXT[histIndex]; lastEditedArray=1; lastEditedIndex=histIndex;
  } else if (calibTarget.equals("EXIT_H1") && screen==Screen.HIST1) {
    H1_EXIT[histIndex] = new float[]{nx,ny,nw,nh}; lastEdited=H1_EXIT[histIndex]; lastEditedArray=3; lastEditedIndex=histIndex;
  } else if (calibTarget.equals("EXIT_H2") && screen==Screen.HIST2) {
    H2_EXIT[histIndex] = new float[]{nx,ny,nw,nh}; lastEdited=H2_EXIT[histIndex]; lastEditedArray=4; lastEditedIndex=histIndex;
  } else if (calibTarget.equals("YES")) {
    BTN_YES = new float[]{nx,ny,nw,nh}; lastEdited=BTN_YES; lastEditedArray=2; lastEditedIndex=-1;
  } else if (calibTarget.equals("BACK_MENU")) {
    BTN_BACK = new float[]{nx,ny,nw,nh}; lastEdited=BTN_BACK; lastEditedArray=2; lastEditedIndex=-1;
  } else if (calibTarget.equals("EXIT_MENU")) {
    BTN_EXIT = new float[]{nx,ny,nw,nh}; lastEdited=BTN_EXIT; lastEditedArray=2; lastEditedIndex=-1;
  } else if (calibTarget.equals("GBACK")) {
    BTN_GBACK = new float[]{nx,ny,nw,nh}; lastEdited=BTN_GBACK; lastEditedArray=2; lastEditedIndex=-1;
  } else if (calibTarget.equals("GNEXT")) {
    BTN_GNEXT = new float[]{nx,ny,nw,nh}; lastEdited=BTN_GNEXT; lastEditedArray=2; lastEditedIndex=-1;
  } else if (calibTarget.equals("GEXIT")) {
    BTN_GEXIT = new float[]{nx,ny,nw,nh}; lastEdited=BTN_GEXIT; lastEditedArray=2; lastEditedIndex=-1;
  }

  dirty = true;
  saveButtonsIfDirty();
}

// ================== UTILIDADES DE INTERACCIÓN Y DEBUG ==================
boolean hit(float[] b){
  float bx=b[0]*width, by=b[1]*height, bw=b[2]*width, bh=b[3]*height;
  return mouseX>=bx && mouseX<=bx+bw && mouseY>=by && mouseY<=by+bh;
}
boolean hitInflate(float[] b, float mx, float my){
  // Igual que hit(), pero expandiendo la caja un margen (mx, my)
  float bx=(b[0]-mx)*width, by=(b[1]-my)*height, bw=(b[2]+2*mx)*width, bh=(b[3]+2*my)*height;
  return mouseX>=bx && mouseX<=bx+bw && mouseY>=by && mouseY<=by+bh;
}
void drawBox(float[] b, int col){
  // Dibuja rectángulo de ayuda para ver las zonas clicables
  noFill(); stroke(col); strokeWeight(2);
  rect(b[0]*width, b[1]*height, b[2]*width, b[3]*height);
}
void drawDebugBoxes(){
  // Muestra las cajas relevantes según la pantalla
  switch (screen){
    case PORTADA: drawBox(BTN_START, color(255,255,0)); break;
    case MENU:
      drawBox(BTN_TRAIN, color(0,200,255));
      drawBox(BTN_GAME , color(0,200,255));
      drawBox(BTN_BACK , color(0,255,0));
      drawBox(BTN_EXIT , color(255,0,0));
      break;
    case HIST1: { int di = safeIndex(histIndex); drawBox(H1_NEXT[di], color(255,255,0)); drawBox(H1_EXIT[di], color(255,0,0)); break; }
    case READY1: drawBox(BTN_YES, color(0,255,0)); break;
    case GAME1:
      drawBox(BTN_GEXIT, color(255,0,0));
      drawBox(BTN_GBACK, color(0,255,0));
      drawBox(BTN_GNEXT, color(255,255,0));
      drawBox(SAFE_BACK, color(0,255,140));
      drawBox(SAFE_EXIT, color(255,120,120));
      break;
    case HIST2: { int di = safeIndex(histIndex); drawBox(H2_NEXT[di], color(255,255,0)); drawBox(H2_EXIT[di], color(255,0,0)); break; }
    case READY2: drawBox(BTN_YES, color(0,255,0)); break;
    case GAME2:
      drawBox(BTN_GEXIT, color(255,0,0));
      drawBox(BTN_GBACK, color(0,255,0));
      drawBox(BTN_GNEXT, color(255,255,0));
      drawBox(SAFE_BACK, color(0,255,140));
      drawBox(SAFE_EXIT, color(255,120,120));
      break;
  }
}
void copyBox(float[] src, float[] dst){ dst[0]=src[0]; dst[1]=src[1]; dst[2]=src[2]; dst[3]=src[3]; }

// ================== PERSISTENCIA DE BOTONES A JSON ==================
void saveButtonsIfDirty(){
  if (!dirty) return;
  try {
    JSONObject root = new JSONObject();
    root.setJSONArray("BTN_START", toJA(BTN_START));
    root.setJSONArray("BTN_TRAIN", toJA(BTN_TRAIN));
    root.setJSONArray("BTN_GAME" , toJA(BTN_GAME));
    root.setJSONArray("BTN_BACK" , toJA(BTN_BACK));
    root.setJSONArray("BTN_EXIT" , toJA(BTN_EXIT));
    root.setJSONArray("BTN_YES"  , toJA(BTN_YES));
    root.setJSONArray("BTN_GBACK", toJA(BTN_GBACK));
    root.setJSONArray("BTN_GNEXT", toJA(BTN_GNEXT));
    root.setJSONArray("BTN_GEXIT", toJA(BTN_GEXIT));
    root.setJSONArray("H1_NEXT", toJA2(H1_NEXT));
    root.setJSONArray("H2_NEXT", toJA2(H2_NEXT));
    root.setJSONArray("H1_EXIT", toJA2(H1_EXIT));
    root.setJSONArray("H2_EXIT", toJA2(H2_EXIT));
    saveJSONObject(root, dataPath("buttons.json"));
  } catch(Exception e){
    println("No se pudo guardar: " + e.getMessage());
  }
  dirty = false;
}
void loadButtonsJSON() {
  // Lee archivo JSON y repuebla las cajas si existe
  File f = new File(dataPath("buttons.json"));
  if (!f.exists()) return;
  try {
    JSONObject root = loadJSONObject(f.getAbsolutePath());
    BTN_START = fromJA(root.getJSONArray("BTN_START"), BTN_START);
    BTN_TRAIN = fromJA(root.getJSONArray("BTN_TRAIN"), BTN_TRAIN);
    BTN_GAME  = fromJA(root.getJSONArray("BTN_GAME"),  BTN_GAME);
    BTN_BACK  = fromJA(root.getJSONArray("BTN_BACK"),  BTN_BACK);
    BTN_EXIT  = fromJA(root.getJSONArray("BTN_EXIT"),  BTN_EXIT);
    BTN_YES   = fromJA(root.getJSONArray("BTN_YES"),   BTN_YES);
    BTN_GBACK = fromJA(root.getJSONArray("BTN_GBACK"), BTN_GBACK);
    BTN_GNEXT = fromJA(root.getJSONArray("BTN_GNEXT"), BTN_GNEXT);
    BTN_GEXIT = fromJA(root.getJSONArray("BTN_GEXIT"), BTN_GEXIT);
    H1_NEXT   = fromJA2(root.getJSONArray("H1_NEXT"), H1_NEXT);
    H2_NEXT   = fromJA2(root.getJSONArray("H2_NEXT"), H2_NEXT);
    H1_EXIT   = fromJA2(root.getJSONArray("H1_EXIT"), H1_EXIT);
    H2_EXIT   = fromJA2(root.getJSONArray("H2_EXIT"), H2_EXIT);
  } catch(Exception e) {
    println("No se pudo leer buttons.json: " + e.getMessage());
  }
}
// Conversión helpers para JSON
JSONArray toJA(float[] a){ JSONArray ja = new JSONArray(); for (int i=0;i<a.length;i++) ja.append(a[i]); return ja; }
float[] fromJA(JSONArray ja, float[] def){ if (ja==null || ja.size()<4) return def; return new float[]{ ja.getFloat(0), ja.getFloat(1), ja.getFloat(2), ja.getFloat(3) }; }
JSONArray toJA2(float[][] a){ JSONArray outer = new JSONArray(); for (int i=0;i<a.length;i++) outer.append(toJA(a[i])); return outer; }
float[][] fromJA2(JSONArray outer, float[][] def){
  if (outer==null || outer.size()!=def.length) return def;
  float[][] r = new float[def.length][4];
  for (int i=0;i<outer.size();i++) r[i] = fromJA(outer.getJSONArray(i), def[i]);
  return r;
}

// ================== JUEGO 1 ==================
class MyGame1 implements MiniGame {
  int W, H;

  // Listas de sitios para clasificar (seguros vs fraudulentos)
  String[] sitiosSeguros = { "https://www.amazon.com","https://www.ebay.com","https://www.etsy.com","https://www.zalando.com","https://www.mercadolibre.com","https://www.bancolibre.com","https://www.youtube.com","https://www.instagram.com","https://www.whatsapp.com","https://www.facebook.com","https://www.canva.com","https://www.google.com","https://es.wikipedia.org","https://www.microsoft.com","https://www.apple.com","https://www.mozilla.org","https://es.khanacademy.org","https://www.netflix.com","https://www.linkedin.com","https://www.reddit.com","https://www.paypal.com","https://www.openai.com" };
  String[] sitiosFraudulentos = { "http://esfakeamazon.net","https://ww.ofertasgratis.ru","htps://www.tienda123.xyz","https:www.paypal.seguro.com","https://no-verificado.shop","htt://www.compras-baratas.net","hps://www.peligratis.tv","https//www.whatmessage.com","http://www.videosvirales.ru","ttps://www.123movies.to","https://w.hackfacebook.net","httpswww.adults-sites-malicious.net","https://wwwbitcoindoubler.biz","hts://www.freefortniteskins.com","http://www.winprizenow.com","htts://www.fake-bankingloging.com","tps://www.robinhood-fake.com","https/www.thepiratebay.org" };

  // Grilla de 3x3
  String[][] nombres = new String[3][3];
  boolean[][] seguros = new boolean[3][3];

  // Carrito y estado
  String[] carrito = new String[5];
  int carritoCount = 0, vidas = 3;

  // Layout de la grilla
  int casillaAncho, casillaAlto, offsetX, offsetY;

  // Tiempo de partida
  int duracion = 30, tStartMs = 0, restante = 30; boolean timerOn = false;

  // UI/estado final
  boolean mostrarMensaje = false, done = false; String result = "menu";
  PImage winImg, loseTImg, loseVImg, overlayImg;
  PFont miFuente, cFuente; // fuentes para texto

  // ----- Ciclo de vida del minijuego -----
  public void init(int w, int h){
    W=w; H=h;
    // Geometría de la grilla
    casillaAncho = W / 4; casillaAlto  = H / 5;
    int gridWidth  = casillaAncho * 3;
    int gridHeight = casillaAlto * 3;
    offsetX = (W - gridWidth) / 2;
    offsetY = (H - gridHeight) / 2 - 40;

    // Carga de fuentes con fallback
    try { miFuente = createFont("Arial-Black-48", 38); cFuente  = createFont("AgencyFB-Bold-48", 20); }
    catch(Exception e){ miFuente = createFont("Arial", 32); cFuente  = createFont("Arial", 20); }

    // Imágenes de resultado
    winImg   = loadAny("ganaste");
    loseTImg = loadAny("perdiste_t");
    loseVImg = loadAny("perdiste_v");
    overlayImg=null;
  }
  public void start(){
    // Resetea partida
    carritoCount=0; vidas=3; mostrarMensaje=false; done=false; result="menu";
    overlayImg=null; tStartMs=millis(); restante=duracion; timerOn=true;
    generarGrid();
  }
  public void update(){
    // Cronómetro y transición a mensaje si se acaba el tiempo
    if (!timerOn || mostrarMensaje || done) return;
    int trans=(millis()-tStartMs)/1000;
    restante=max(0, duracion-trans);
    if (restante<=0){ timerOn=false; mostrarMensaje=true; overlayImg=(loseTImg!=null?loseTImg:winImg); }
  }
  public void draw(){
    // Dibuja grilla, textos y HUD
    pushStyle(); rectMode(CORNER);
    for (int f=0; f<3; f++) for (int c=0; c<3; c++){
      int x=offsetX+c*casillaAncho, y=offsetY+f*casillaAlto;
      fill(255,50); stroke(255); strokeWeight(2); rect(x,y,casillaAncho,casillaAlto);
      fill(255); noStroke(); textAlign(CENTER,CENTER);

      // Tamaño reducido pero legible, respetando la tipografía cargada
      if (cFuente != null)      textFont(cFuente, 16);
      else if (miFuente != null) textFont(miFuente, 16);
      else                       textSize(16);

      text(nombres[f][c], x, y, casillaAncho, casillaAlto);
    }
    // HUD (vidas, tiempo, lista de carrito)
    int estadoY = offsetY + casillaAlto * 3 + 36;
    float s=28, esp=8, totalW=s*3+esp*2, heartsX=width/2-totalW/2, heartsY=estadoY-6;
    drawHeart(heartsX + s*0.5f, heartsY, s, vidas >= 1);
    drawHeart(heartsX + s*1.5f + esp, heartsY, s, vidas >= 2);
    drawHeart(heartsX + s*2.5f + esp*2.0f, heartsY, s, vidas >= 3);

    fill(255); textAlign(CENTER, TOP); textSize(20);
    text("🛒 " + carritoCount + "/5    ⏳ " + restante + "s", width/2, estadoY + 24);

    textSize(18);
    for (int i=0;i<carritoCount;i++) text((i+1)+". "+carrito[i], width/2, estadoY+56+i*22);

    // Overlay de fin de tiempo o victoria/derrota
    if (mostrarMensaje && overlayImg!=null) drawCenteredImage(overlayImg, 0.60);
    popStyle();
  }
  public void mousePressed(int x, int y){
    // Click durante mensaje cierra overlay y termina partida
    if (mostrarMensaje){ mostrarMensaje=false; done=true; overlayImg=null; return; }
    if (done) return;

    // Detección de casilla clicada
    int col=(x-offsetX)/casillaAncho, fila=(y-offsetY)/casillaAlto;
    if (fila>=0 && fila<3 && col>=0 && col<3){
      boolean esSeguro=seguros[fila][col]; String nombre=nombres[fila][col];

      // Lógica: sumar al carrito si es seguro, perder vida si no
      if (esSeguro){
        boolean rep=false;
        for (int i=0;i<carritoCount;i++){ if (carrito[i].equals(nombre)){rep=true; break;} }
        if (!rep && carritoCount<5) carrito[carritoCount++]=nombre;
      } else {
        vidas=max(0, vidas-1);
      }

      // Refresca grilla cada 3 eventos (para variar)
      if ((carritoCount + (3 - vidas)) % 3 == 0) generarGrid();

      // Condiciones de fin
      if (vidas<=0){ mostrarMensaje=true; overlayImg=loadAny("perdiste_v"); }
      else if (carritoCount>=5){ mostrarMensaje=true; overlayImg=loadAny("ganaste"); }
    }
  }
  public void keyPressed(char k, int keyCode){ if (k=='r'||k=='R') start(); }
  public void keyReleased(char k, int keyCode){}
  public boolean isFinished(){ return done; }
  public String  getResult(){  return "menu"; }

  // ----- Genera contenido aleatorio de la grilla (5 seguros, 4 falsos) -----
  void generarGrid(){
    String[] sel=new String[9]; boolean[] tipo=new boolean[9]; int count=0;
    for (int i=0;i<5;i++){ int idx=int(random(sitiosSeguros.length)); sel[count]=sitiosSeguros[idx]; tipo[count]=true; count++; }
    for (int i=0;i<4;i++){ int idx=int(random(sitiosFraudulentos.length)); sel[count]=sitiosFraudulentos[idx]; tipo[count]=false; count++; }
    // Mezcla aleatoria
    for (int i=0;i<9;i++){ int j=int(random(9)); String tn=sel[i]; boolean tt=tipo[i]; sel[i]=sel[j]; tipo[i]=tipo[j]; tipo[j]=tt; sel[j]=tn; }
    // Copia a la matriz
    int index=0; for (int f=0;f<3;f++) for (int c=0;c<3;c++){ nombres[f][c]=sel[index]; seguros[f][c]=tipo[index]; index++; }
  }

  // ----- Dibuja corazones de vida -----
  void drawHeart(float cx, float cy, float s, boolean filled){
    pushStyle(); if (filled) fill(220,0,60); else noFill(); stroke(255); strokeWeight(2);
    float r=s*0.32f; ellipse(cx - s*0.25f, cy - s*0.18f, r*2, r*2); ellipse(cx + s*0.25f, cy - s*0.18f, r*2, r*2);
    beginShape(); vertex(cx - s*0.5f, cy - s*0.02f); vertex(cx + s*0.5f, cy - s*0.02f); vertex(cx, cy + s*0.62f); endShape(CLOSE); popStyle();
  }

  // ----- Dibuja imagen centrada escalada a un factor de pantalla -----
  void drawCenteredImage(PImage img, double factor){
    if (img==null) return; float maxW=(float)(width*factor), maxH=(float)(height*factor);
    float s=min(maxW/img.width, maxH/img.height); float w=img.width*s, h=img.height*s;
    image(img, (width-w)/2f, (height-h)/2f, w, h);
  }
}

// ================== JUEGO 2 ==================
class MyGame2 implements MiniGame {
  int W, H;

  // Jugador y área de juego
  float jugX, jugY;
  int vidas, puntaje; 
  float zonaXmin, zonaXmax;
  float tamEnt;
  float tamJug = 80;
  float velJug;
  int tiempoInicio;
  int etapa = 1;

  // Disparos
  int maxDis = 5;
  float[] disX = new float[maxDis];
  float[] disY = new float[maxDis];
  boolean[] disAct = new boolean[maxDis];
  boolean[] disTriple = new boolean[maxDis];

  // Enemigos
  int maxEne = 10;
  float[] eneX = new float[maxEne];
  float[] eneY = new float[maxEne];
  boolean[] eneAct = new boolean[maxEne];

  // Amigos (objetivos que penalizan)
  int maxAmi = 5;
  float[] amiX = new float[maxAmi];
  float[] amiY = new float[maxAmi];
  boolean[] amiAct = new boolean[maxAmi];

  // Controles
  boolean izqPres, derPres, espPres;

  // Poder: Disparo triple
  boolean poderTriple = false;
  boolean tripleDisponible = false;
  int tiempoActivacionTriple;
  int tiempoRecargaTriple = 5000;
  int duracionTriple = 3000;

  // Poder: Lento (ralentiza el juego)
  boolean poderLentoListo = false;
  boolean poderLentoActivo = false;
  int tiempoRecargaLento = 10000;
  int duracionLento = 5000;
  int ultimoUsoLento = 0;
  float factorVelocidad = 1.0;

  // Recursos gráficos/sonoros
  PImage imgJugador, imgEnemigo, imgAmigo, imgDisparo, Triple, Lento;
  PFont fuentePixel;
  SoundFile sndDisparo, sndEnemigo, sndAmigo, sndPoder, sndVictoria;

  // Estado de fin
  boolean juegoTerminado = false;
  boolean jugadorGano = false;

  // ----- Ciclo de vida -----
  public void init(int w, int h){
    W=w; H=h;
    tamEnt = W * 0.04f;
    velJug = W * 0.007f;

    // Carga de imágenes y fuentes
    imgJugador = loadImage("jugador.png");
    imgEnemigo = loadImage("enemigo.png");
    imgAmigo   = loadImage("amigo.png");
    imgDisparo = loadImage("disparo.png");
    Triple     = loadImage("poderTriple.png");
    Lento      = loadImage("poderLento.png");

    try { fuentePixel = createFont("PressStart2P.ttf", 22); }
    catch(Exception e){ fuentePixel = createFont("Arial", 22); }

    // Efectos de sonido
    sndDisparo  = loadSnd("disparoSound.wav");
    sndEnemigo  = loadSnd("enemigoSound.wav");
    sndAmigo    = loadSnd("amigoSound.wav");
    sndPoder    = loadSnd("poderSound.wav");
    sndVictoria = loadSnd("victorySound.wav");
  }

  public void start(){
    // Reset de estado
    jugX = W/2f; jugY = H - 80; vidas = 3; puntaje = 0;
    zonaXmin = W * 0.25f; zonaXmax = W * 0.75f;
    tiempoInicio = millis();
    tiempoActivacionTriple = millis() - tiempoRecargaTriple;
    ultimoUsoLento = millis() - tiempoRecargaLento;
    poderTriple=false; tripleDisponible=false;
    poderLentoListo=false; poderLentoActivo=false; factorVelocidad=1.0; etapa=1;

    // Limpia entidades
    for (int i=0;i<maxDis;i++){ disAct[i]=false; disTriple[i]=false; }
    for (int i=0;i<maxEne;i++) eneAct[i]=false;
    for (int i=0;i<maxAmi;i++) amiAct[i]=false;

    juegoTerminado=false; jugadorGano=false;
  }

  public void update(){
    if (juegoTerminado) return;
    moverJugador();
    moverEntidades();
    moverDisparos();
    detectarColisiones();
    generarEntidad();
    actualizarEtapa();
    controlarPoderes();

    // Condiciones de fin
    if (vidas <= 0) { jugadorGano=false; terminarJuego(); }
    if (puntaje >= 200) { jugadorGano=true; terminarJuego(); }
  }

  public void draw(){
    // Dibuja HUD, jugador, entidades y, si aplica, final
    pushStyle(); pushMatrix();
    dibujarMargen();
    dibujarTodo();
    if (juegoTerminado) mostrarPantallaFinal();
    popMatrix(); popStyle();
    imageMode(CORNER); rectMode(CORNER); textAlign(LEFT, BASELINE);
  }

  public void mousePressed(int x, int y) { }

  public void keyPressed(char k, int keyCode){
    if (juegoTerminado){ if (k=='r'||k=='R') start(); return; }
    if (k == ' ') { espPres = true; disparar(); }
    if (keyCode == LEFT)  izqPres = true;
    if (keyCode == RIGHT) derPres = true;
    if (k=='v' || k=='V') {
      // Activa triple si ya se recargó
      if (millis() - tiempoActivacionTriple >= tiempoRecargaTriple) {
        poderTriple = true; tripleDisponible = false; tiempoActivacionTriple = millis();
        if (sndPoder!=null) sndPoder.play();
      }
    }
    if (k=='b' || k=='B') activarPoderLento();
  }
  public void keyReleased(char k, int keyCode){
    if (keyCode == LEFT)  izqPres = false;
    if (keyCode == RIGHT) derPres = false;
    if (k == ' ') espPres = false;
  }
  public boolean isFinished(){ return false; }
  public String  getResult(){  return jugadorGano ? "win" : "lose"; }

  // ----- LÓGICA DEL JUEGO -----
  void moverJugador() {
    if (izqPres && jugX > zonaXmin + tamJug/2) jugX -= velJug;
    if (derPres && jugX < zonaXmax - tamJug/2) jugX += velJug;
    jugX = constrain(jugX, zonaXmin + tamJug/2, zonaXmax - tamJug/2);
  }
  void disparar() {
    if (sndDisparo!=null) sndDisparo.play();
    for (int i = 0; i < maxDis; i++) if (!disAct[i]) {
      disX[i] = jugX; disY[i] = jugY - tamJug/2; disAct[i] = true; disTriple[i] = poderTriple; break;
    }
  }
  void generarEntidad() {
    // Frecuencia de spawn según etapa
    int intervalo = (etapa == 1) ? 50 : (etapa == 2) ? 35 : 25;
    if (frameCount % intervalo == 0) {
      float tipo = random(1);
      if (tipo < 0.7) activarEnemigo(); else activarAmigo();
    }
  }
  void activarEnemigo() { for (int i = 0; i < maxEne; i++) if (!eneAct[i]) { eneX[i]=random(zonaXmin+tamEnt, zonaXmax-tamEnt); eneY[i]=0; eneAct[i]=true; break; } }
  void activarAmigo() { for (int i = 0; i < maxAmi; i++) if (!amiAct[i]) { amiX[i]=random(zonaXmin+tamEnt, zonaXmax-tamEnt); amiY[i]=0; amiAct[i]=true; break; } }
  void moverEntidades() {
    for (int i=0;i<maxEne;i++) if (eneAct[i]) { eneY[i]+=3*factorVelocidad; if (eneY[i]>H){ eneAct[i]=false; vidas--; } }
    for (int i=0;i<maxAmi;i++) if (amiAct[i]) { amiY[i]+=3*factorVelocidad; if (amiY[i]>H) amiAct[i]=false; }
  }
  void moverDisparos() { for (int i=0;i<maxDis;i++) if (disAct[i]) { disY[i]-=8; if (disY[i]<0) disAct[i]=false; } }
  void detectarColisiones() {
    // Disparo vs Enemigo / Amigo
    for (int d=0; d<maxDis; d++) {
      if (!disAct[d]) continue;
      for (int e=0; e<maxEne; e++) {
        if (eneAct[e] && dist(disX[d], disY[d], eneX[e], eneY[e]) < 30) {
          disAct[d]=false; eneAct[e]=false; puntaje+=10;
          if (sndEnemigo!=null) sndEnemigo.play();
          break;
        }
      }
      if (!disAct[d]) continue;
      for (int a=0; a<maxAmi; a++) {
        if (amiAct[a] && dist(disX[d], disY[d], amiX[a], amiY[a]) < 30) {
          disAct[d]=false; amiAct[a]=false; vidas--;
          if (sndAmigo!=null) sndAmigo.play();
          break;
        }
      }
    }
  }
  void controlarPoderes() {
    // Ventana de triple activo y recarga
    if (poderTriple && millis() - tiempoActivacionTriple >= duracionTriple) poderTriple = false;
    if (!poderTriple && millis() - tiempoActivacionTriple >= tiempoRecargaTriple) tripleDisponible = true;

    // Lento: ventana activa y recarga
    if (poderLentoActivo && millis() - ultimoUsoLento > duracionLento) { poderLentoActivo=false; factorVelocidad=1.0; ultimoUsoLento=millis(); }
    if (!poderLentoActivo && millis() - ultimoUsoLento > tiempoRecargaLento) poderLentoListo = true;
  }
  void activarPoderLento() { if (poderLentoListo && !poderLentoActivo) { poderLentoActivo=true; poderLentoListo=false; ultimoUsoLento=millis(); factorVelocidad=0.4; if (sndPoder!=null) sndPoder.play(); } }
  void actualizarEtapa() { int t = millis()-tiempoInicio; if (t>10000) etapa=3; else if (t>5000) etapa=2; else etapa=1; }

  // ----- DIBUJO Y HUD -----
  void dibujarTodo() {
    imageMode(CENTER);
    // Jugador
    if (imgJugador != null) image(imgJugador, jugX, jugY, tamJug, tamJug);
    else { fill(0,200,255); noStroke(); rectMode(CENTER); rect(jugX, jugY, tamJug, tamJug); }

    // Enemigos
    for (int i=0;i<maxEne;i++) if (eneAct[i]) {
      if (imgEnemigo!=null) image(imgEnemigo, eneX[i], eneY[i], tamEnt, tamEnt);
      else { fill(255,60,60); rect(eneX[i], eneY[i], tamEnt, tamEnt); }
    }

    // Amigos
    for (int i=0;i<maxAmi;i++) if (amiAct[i]) {
      if (imgAmigo!=null) image(imgAmigo, amiX[i], amiY[i], tamEnt, tamEnt);
      else { fill(120,255,120); rect(amiX[i], amiY[i], tamEnt, tamEnt); }
    }

    // Disparos (simple y triple)
    for (int i=0;i<maxDis;i++) if (disAct[i]) {
      if (disTriple[i]) {
        float sep=35, ang=radians(15), brillo=(sin(millis()*0.01)+1)*127;
        pushStyle(); tint(255, 180 + (int)brillo);
        pushMatrix(); translate(disX[i]-sep, disY[i]); rotate(-ang); if (imgDisparo!=null) image(imgDisparo,-15,-40,30,80); else rect(disX[i]-sep, disY[i], 6, 40); popMatrix();
        pushMatrix(); translate(disX[i], disY[i]); if (imgDisparo!=null) image(imgDisparo,-15,-40,30,80); else rect(disX[i], disY[i], 6, 40); popMatrix();
        pushMatrix(); translate(disX[i]+sep, disY[i]); rotate(ang); if (imgDisparo!=null) image(imgDisparo,-15,-40,30,80); else rect(disX[i]+sep, disY[i], 6, 40); popMatrix();
        popStyle();
      } else {
        if (imgDisparo!=null) image(imgDisparo, disX[i], disY[i], 30, 80);
        else { stroke(255); line(disX[i], disY[i], disX[i], disY[i]-30); }
      }
    }

    // HUD
    fill(255); textSize(24); textAlign(LEFT);
    text("Vidas: " + vidas, 20, 30); text("Puntos: " + puntaje, 20, 60); text("Etapa: " + etapa, 20, 90);
    mostrarEstadoPoderes();
  }

  void mostrarEstadoPoderes() {
    // Muestra panel lateral con estado y tecla de activación
    textFont(fuentePixel); textAlign(CENTER, CENTER); imageMode(CENTER);
    float ancho = W * 0.15f, alto = H * 0.25f, margen = 20, sep = 60;
    float xBase = W - (ancho/2) - margen, yTriple = margen + alto/2, yLento = yTriple + alto + sep;
    dibujarPoder(Triple, xBase, yTriple, ancho, alto, tripleDisponible, poderTriple, (tiempoRecargaTriple - (millis() - tiempoActivacionTriple))/1000, "TRIPLE", "V");
    dibujarPoder(Lento, xBase, yLento, ancho, alto, poderLentoListo, poderLentoActivo, (tiempoRecargaLento - (millis() - ultimoUsoLento))/1000, "LENTO", "B");
  }
  void dibujarPoder(PImage img, float x, float y, float w, float h, boolean disponible, boolean activo, int restante, String nombre, String tecla) {
    // Dibuja tarjeta del poder con borde reactivo y texto de estado
    if (restante<0) restante=0; pushMatrix(); pushStyle();
    float esc = disponible ? (1.0 + 0.01 * sin(millis()*0.008)) : 1.0;
    strokeWeight(disponible?6:2); stroke(disponible?color(0,255,0):color(255)); noFill(); rectMode(CENTER); rect(x,y,w*esc+8,h*esc+8,20);
    if (img!=null) image(img, x, y, w*esc, h*esc);
    fill(255); noStroke(); textSize(18); textAlign(CENTER, CENTER);
    String t = activo ? (nombre+" ACTIVO") : (disponible ? (nombre+" LISTO") : (nombre+" "+restante+"s")); text(t, x, y + h/2 + 20);
    textAlign(LEFT, CENTER); textSize(26); fill(disponible?color(0,255,0):color(180)); text(tecla, x + w/2 + 30, y);
    popStyle(); popMatrix();
  }
  void dibujarMargen() { pushStyle(); noFill(); stroke(255); strokeWeight(4); rect(zonaXmin, 0, zonaXmax - zonaXmin, H); popStyle(); }

  // ----- Final de partida -----
  void terminarJuego(){
    juegoTerminado = true;
    if (jugadorGano && sndVictoria!=null) sndVictoria.play();
  }
  void mostrarPantallaFinal() {
    fill(0,0,0,150); noStroke(); rectMode(CENTER); rect(W/2f, H/2f, W*0.7f, H*0.3f);
    textAlign(CENTER,CENTER); textSize(36); fill(jugadorGano?color(0,255,150):color(255,80,80));
    text(jugadorGano ? "¡LOS ESTAFADORES HAN SIDO ELIMINADOS!" : "GAME OVER", W/2f, H/2f-20);
    fill(240); textSize(20); text("R = Reiniciar   |   ESC/Q = Salir", W/2f, H/2f+40);
  }

  // Detiene efectos en curso (no la música global)
  void stopAudio(){
    try{
      if (sndDisparo!=null && sndDisparo.isPlaying()) sndDisparo.stop();
      if (sndEnemigo!=null && sndEnemigo.isPlaying()) sndEnemigo.stop();
      if (sndAmigo  !=null && sndAmigo.isPlaying())   sndAmigo.stop();
      if (sndPoder  !=null && sndPoder.isPlaying())   sndPoder.stop();
      if (sndVictoria!=null && sndVictoria.isPlaying()) sndVictoria.stop();
    }catch(Exception e){
      println("stopAudio(): " + e.getMessage());
    }
  }
}

// ================== DIBUJA IMAGEN DE FONDO A 'COVER' ==================
void drawBackgroundCover(PImage img){
  if (img == null) return;
  imageMode(CORNER);
  float s = max(width / (float)img.width, height / (float)img.height);
  float w = img.width * s;
  float h = img.height * s;
  float x = (width  - w) / 2f;
  float y = (height - h) / 2f;
  image(img, x, y, w, h);
}
