#include <string>
#include <unistd.h>
#include "components/ControllerActivityComponent.h"

#include "resources/TextureResource.h"
#include "utils/StringUtil.h"
#include "ThemeData.h"
#include "InputManager.h"
#include "Settings.h"
#include "platform.h"
#include "utils/FileSystemUtil.h"

// MaximotOS: lectura nativa de red (sin nmcli ni daemon)
#include <atomic>
#include <chrono>
#include <thread>
#include <cstring>
#include <cerrno>
#include <dirent.h>
#include <fcntl.h>
#include <poll.h>
#include <arpa/inet.h>
#include <netinet/in.h>
#include <sys/socket.h>

// #define DEVTEST

#define PLAYER_PAD_TIME_MS		 150
#define UPDATE_NETWORK_DELAY 5000
#define UPDATE_BLUETOOTH_DELAY 5000
#define UPDATE_BATTERY_DELAY	10000

ControllerActivityComponent::ControllerActivityComponent(Window* window) : GuiComponent(window)
{
	init();
}

void ControllerActivityComponent::init()
{
	mBatteryFont = nullptr;
	mBatteryText = nullptr;
	mBatteryTextX = -999;

	mView = CONTROLLERS;
	
	mBatteryInfo = BatteryInformation();
	mBatteryCheckTime = UPDATE_BATTERY_DELAY;

	mNetworkCheckTime = UPDATE_NETWORK_DELAY;
	mNetworkConnected = false;
	mNetworkState = 0;
	mBluetoothState = 0;
	mBluetoothCheckTime = UPDATE_BLUETOOTH_DELAY;
	mWifiFlagThrottle = 0;
	mBtFlagThrottle = 0;
	mHasBluetoothHardware = Utils::FileSystem::exists("/sys/class/bluetooth/hci0");

	mColorShift = 0xFFFFFF99;
	mTextColor = 0xFFFFFFFF;
	mHasTextColor = false;
	mActivityColor = 0xFF000066;
	mHotkeyColor = 0x0000FF66;

	mPadTexture = nullptr;
	mHorizontalAlignment = ALIGN_LEFT;
	mSpacing = (int)(Renderer::getScreenHeight() / 200.0f);

	float itemSize = Renderer::getScreenHeight() / 100.0f;
	mSize = Vector2f(itemSize * MAX_PLAYERS + mSpacing * (MAX_PLAYERS - 1), itemSize);

	float margin = (int)(Renderer::getScreenHeight() / 280.0f);
	mPosition = Vector3f(margin, Renderer::getScreenHeight() - mSize.y() - margin, 0.0f);

	/*for (int i = 0; i < MAX_PLAYERS; i++)
		mPads[i].reset();*/

	updateNetworkInfo();
	updateBluetoothInfo();
	updateBatteryInfo();
}

void ControllerActivityComponent::setColorShift(unsigned int color)
{
	mColorShift = color;
}

void ControllerActivityComponent::onPositionChanged()
{
	mBatteryText = nullptr;
	mBatteryFont = nullptr;

	for (int idx = 0; idx < MAX_PLAYERS; idx++)
		mPads[idx].batteryText = nullptr;
}

void ControllerActivityComponent::onSizeChanged()
{	
	mBatteryText = nullptr;
	mBatteryFont = nullptr;

	for (int idx = 0; idx < MAX_PLAYERS; idx++)
		mPads[idx].batteryText = nullptr;

	if (mSize.y() > 0 && mPadTexture)
	{
		size_t heightPx = (size_t)Math::round(mSize.y());
		mPadTexture->rasterizeAt(heightPx, heightPx);
	}	
}

bool ControllerActivityComponent::input(InputConfig* config, Input input)
{
/*
	if (config->getDeviceIndex() != -1 && (input.type == TYPE_BUTTON || input.type == TYPE_HAT))
	{
		int idx = config->getDeviceIndex();
		if (idx >= 0 && idx < MAX_PLAYERS)
		{
			for (int i = 0; i < MAX_PLAYERS; i++)
			{
				if (mPads[i].index == idx)
				{
					mPads[i].keyState = config->isMappedTo("hotkey", input) ? 2 : 1;
					mPads[i].timeOut = PLAYER_PAD_TIME_MS;
					break;
				}
			}
		}
	}
*/
	return false;
}

void ControllerActivityComponent::update(int deltaTime)
{
	GuiComponent::update(deltaTime);

	// Throttle flag-file-triggered updates to at most once per 2 seconds
	// to prevent shell command storms when udev/NM events fire rapidly
	mWifiFlagThrottle += deltaTime;
	mBtFlagThrottle += deltaTime;

	// MaximotOS: ya no se revisan banderas en /tmp en cada cuadro (eran 2 llamadas
	// al sistema por cuadro, ~120 por segundo); la red se lee nativa cada 5 s.
#if 0
	if (access("/tmp/es-wifi-changed", F_OK) == 0 && mWifiFlagThrottle >= 2000) {
		remove("/tmp/es-wifi-changed");
		mWifiFlagThrottle = 0;
		updateNetworkInfo();
		mNetworkCheckTime = 0;
	}
	if (access("/tmp/es-bt-changed", F_OK) == 0 && mBtFlagThrottle >= 2000) {
		remove("/tmp/es-bt-changed");
		mBtFlagThrottle = 0;
		updateBluetoothInfo();
		mBluetoothCheckTime = 0;
	}
#endif
	if ((mView & BLUETOOTH) && mHasBluetoothHardware)
	{
		mBluetoothCheckTime += deltaTime;
		if (mBluetoothCheckTime >= UPDATE_BLUETOOTH_DELAY)
			{ mBluetoothCheckTime = 0; updateBluetoothInfo(); }
	}

	if (mView & BATTERY)
	{
		mBatteryCheckTime += deltaTime;
		if (mBatteryCheckTime >= UPDATE_BATTERY_DELAY)
		{
			updateBatteryInfo();
			mBatteryCheckTime = 0;
		}
	}
	
	if (mView & NETWORK)
	{
		mNetworkCheckTime += deltaTime;
		if (mNetworkCheckTime >= UPDATE_NETWORK_DELAY)
		{
			updateNetworkInfo();
			mNetworkCheckTime = 0;
		}
	}

	/*if (mView & CONTROLLERS)
	{
		for (int i = 0; i < MAX_PLAYERS; i++)
		{
			PlayerPad& pad = mPads[i];
			if (pad.timeOut == 0)
				continue;

			pad.timeOut -= deltaTime;
			if (pad.timeOut <= 0)
			{
				pad.timeOut = 0;
				pad.keyState = 0;
			}
		}
	}*/
}

void ControllerActivityComponent::render(const Transform4x4f& parentTrans)
{
	if (!isVisible())
		return;

	Transform4x4f trans = parentTrans * getTransform();
	if (!Renderer::isVisibleOnScreen(trans.translation().x(), trans.translation().y(), mSize.x(), mSize.y()))
		return;

	Renderer::setMatrix(trans);

	if (Settings::getInstance()->getBool("DebugImage"))
		Renderer::drawRect(0.0f, 0.0f, mSize.x(), mSize.y(), 0xFFFF0090, 0xFFFF0090);

	float x = 0;
	float szW = mSize.y();
	float szH = mSize.y();

	int itemsWidth = 0;
	float batteryTextOffset = 0;

	//bool showControllerActivity = Settings::getInstance()->getBool("ShowControllerActivity");
	//bool showControllerBattery = showControllerActivity && Settings::getInstance()->getBool("ShowBatteryIndicator");
/*
	if ((mView & CONTROLLERS) && showControllerActivity)
	{	
		auto playerJoysticks = InputManager::getInstance()->lastKnownPlayersDeviceIndexes();

		int padCount = 0;

		for (int player = 0; player < MAX_PLAYERS; player++)
			mPads[player].index = -1;

		for (int player = 0; player < MAX_PLAYERS; player++)
		{
			auto it = playerJoysticks.find(player);
			if (it == playerJoysticks.cend() || it->second.index < 0 || it->second.index >= MAX_PLAYERS)
				continue;

			mPads[player].index = it->second.index;
			mPads[player].batteryLevel = it->second.batteryLevel;
		}

		for (int idx = 0; idx < MAX_PLAYERS; idx++)
		{
			auto pad = mPads[idx];
			if (pad.index < 0)
				continue;

			itemsWidth += szW + mSpacing;

			if (showControllerBattery && pad.batteryLevel >= 0)
			{
				if (mBatteryFont == nullptr)
					mBatteryFont = Font::get(szH * (Renderer::isSmallScreen() ? 0.55f : 0.70f), FONT_PATH_REGULAR);

				std::string batteryTextValue = std::to_string(pad.batteryLevel) + "% ";

				auto sz = mBatteryFont->sizeText(batteryTextValue, 1.0);

				if (mPads[idx].batteryTextValue != batteryTextValue)
					mPads[idx].batteryText = nullptr;

				mPads[idx].batteryTextValue = batteryTextValue;
				mPads[idx].batteryTextSize = sz.x();

				itemsWidth += sz.x() + mSpacing;
				batteryTextOffset = mSize.y() / 2.0f - sz.y() / 2.0f;
			}
		}
	}
*/
	// MaximotOS: el icono de red solo ocupa lugar si hay alguna conexion (estado >= 1)
	if ((mView & NETWORK) && mNetworkState >= 1 && (mNetworkImage != nullptr || mNetworkActiveImage != nullptr))
		itemsWidth += szW + mSpacing; // getTextureSize(mNetworkImage).x()

	// MaximotOS: Bluetooth solo si existe el adaptador
	if ((mView & BLUETOOTH) && mHasBluetoothHardware && mBluetoothState >= 0)
		itemsWidth += szW + mSpacing;

	auto batteryText = std::to_string(mBatteryInfo.level) + "%";

	// MaximotOS: la pila se dibuja con su proporcion real (antes se encogia a un cuadro)
	float batteryW = szW;
	if (mBatteryImage != nullptr)
	{
		auto src = mBatteryImage->getSourceImageSize();
		if (src.x() > 0 && src.y() > 0)
			batteryW = szH * (src.x() / src.y());
	}
	// MaximotOS: separacion entre la pila y el porcentaje
	float batteryTextGap = szH * 0.30f;

	if ((mView & BATTERY) && mBatteryInfo.hasBattery && mBatteryImage != nullptr)
	{
		itemsWidth += batteryW + mSpacing;
		//itemsWidth += getTextureSize(mBatteryImage).x() + mSpacing;

		if (Settings::getInstance()->getString("ShowBattery") == "text")
		{
			if (mBatteryFont == nullptr)
				mBatteryFont = Font::get(szH * (Renderer::isSmallScreen() ? 0.55f : 0.70f), FONT_PATH_REGULAR);

			auto sz = mBatteryFont->sizeText(batteryText, 1.0);
			itemsWidth += batteryTextGap + sz.x() + mSpacing;
			batteryTextOffset = mSize.y() / 2.0f - sz.y() / 2.0f;
		}
	}

	if (mHorizontalAlignment == ALIGN_CENTER)
		x = mSize.x() / 2.0f - itemsWidth / 2.0f;	
	else if (mHorizontalAlignment == ALIGN_RIGHT)
		x = mSize.x() - itemsWidth;

	/*if ((mView & CONTROLLERS) && showControllerActivity)
	{
		for (int idx = 0; idx < MAX_PLAYERS; idx++)
		{
			auto pad = mPads[idx];
			if (pad.index < 0)
				continue;

			unsigned int padcolor = mColorShift;
			if (pad.keyState == 1)
				padcolor = mActivityColor;
			else if (pad.keyState == 2)
				padcolor = mHotkeyColor;

			if (mPadTexture && mPadTexture->bind())
				x += renderTexture(x, szW, mPadTexture, padcolor);
			else
			{
				Renderer::drawRect(x, 0.0f, szW, szH, padcolor);
				x += szW + mSpacing;
			}

			if (showControllerBattery && pad.batteryLevel >= 0 && mBatteryFont != nullptr)
			{
				if (mPads[idx].batteryText == nullptr)
					mPads[idx].batteryText = std::unique_ptr<TextCache>(mBatteryFont->buildTextCache(pad.batteryTextValue, Vector2f(x, batteryTextOffset), mColorShift, mSize.x(), Alignment::ALIGN_LEFT, 1.0f));

				mPads[idx].batteryText->setColor(padcolor);
				mBatteryFont->renderTextCache(mPads[idx].batteryText.get());
				x += pad.batteryTextSize + mSpacing;
			}
			else
				mPads[idx].batteryText = nullptr;
		}
	}*/
	
	// MaximotOS: 2 = con internet (network.svg), 1 = cable sin internet (network_active.svg),
	// 0 = sin conexion: no se dibuja nada (antes salia un WiFi tachado)
	if ((mView & NETWORK) && mNetworkState == 2 && mNetworkImage != nullptr)
		x += renderTexture(x, szW, mNetworkImage, mColorShift);
	else if ((mView & NETWORK) && mNetworkState == 1 && mNetworkActiveImage != nullptr)
		x += renderTexture(x, szW, mNetworkActiveImage, mColorShift);
#if 0 // MaximotOS: estados del daemon anterior (compartir/servicio/apagado)
	if ((mView & NETWORK) && mNetworkState == 3 && mNetworkShareImage != nullptr)
		x += renderTexture(x, szW, mNetworkShareImage, mColorShift);
	else if ((mView & NETWORK) && mNetworkState == 4 && mNetworkServiceImage != nullptr)
		x += renderTexture(x, szW, mNetworkServiceImage, mColorShift);
	else if ((mView & NETWORK) && mNetworkState == 2 && mNetworkImage != nullptr)
		x += renderTexture(x, szW, mNetworkImage, mColorShift);
	else if ((mView & NETWORK) && mNetworkState == 1 && mNetworkActiveImage != nullptr)
		x += renderTexture(x, szW, mNetworkActiveImage, mColorShift);
	else if ((mView & NETWORK) && mNetworkState == 0 && mNetworkOffImage != nullptr)
		x += renderTexture(x, szW, mNetworkOffImage, mColorShift);
#endif

	if (!mHasBluetoothHardware || mBluetoothState < 0)
		; // MaximotOS: sin adaptador Bluetooth no se dibuja
	else if ((mView & BLUETOOTH) && mBluetoothState == 2 && mBluetoothImage != nullptr)
		x += renderTexture(x, szW, mBluetoothImage, mColorShift);
	else if ((mView & BLUETOOTH) && mBluetoothState == 1 && mBluetoothActiveImage != nullptr)
		x += renderTexture(x, szW, mBluetoothActiveImage, mColorShift);
	else if ((mView & BLUETOOTH) && mBluetoothState == 0 && mBluetoothOffImage != nullptr)
		x += renderTexture(x, szW, mBluetoothOffImage, mColorShift);

	if ((mView & BATTERY) && mBatteryInfo.hasBattery && mBatteryImage != nullptr)
	{
		x += renderTexture(x, batteryW, mBatteryImage, mColorShift);

		if (mBatteryFont != nullptr && Settings::getInstance()->getString("ShowBattery") == "text")
		{
			x += batteryTextGap;
			// MaximotOS: el porcentaje usa textColor del tema; si no hay, el color de siempre
			unsigned int textColor = mHasTextColor ? mTextColor : mColorShift;
			if (mBatteryText == nullptr || mBatteryTextX != x)
			{
				mBatteryTextX = x;
				mBatteryText = std::unique_ptr<TextCache>(mBatteryFont->buildTextCache(batteryText, Vector2f(x, batteryTextOffset), textColor, mSize.x(), Alignment::ALIGN_LEFT, 1.0f));
			}

			mBatteryFont->renderTextCache(mBatteryText.get());
		}
	}

	renderChildren(trans);
}

void ControllerActivityComponent::applyTheme(const std::shared_ptr<ThemeData>& theme, const std::string& view, const std::string& element, unsigned int properties)
{	
	init();

	GuiComponent::applyTheme(theme, view, element, properties);

	using namespace ThemeFlags;

	const ThemeData::ThemeElement* elem = theme->getElement(view, element, element);
	if (elem == nullptr)
		return;

	if (properties & PATH)
	{		
		// Controllers
		if (elem->has("imagePath") && ResourceManager::getInstance()->fileExists(elem->get<std::string>("imagePath")))
			mPadTexture = TextureResource::get(elem->get<std::string>("imagePath"), false, true);

		// Wifi
		if (elem->has("networkIcon"))
		{
			if (ResourceManager::getInstance()->fileExists(elem->get<std::string>("networkIcon")))
			{
				mView |= ActivityView::NETWORK;
				mNetworkImage = TextureResource::get(elem->get<std::string>("networkIcon"), false, true);
			}
			else
				mNetworkImage = nullptr;
		}

		// Battery
		if (elem->has("incharge") && ResourceManager::getInstance()->fileExists(elem->get<std::string>("incharge")))
		{
			mView |= ActivityView::BATTERY;
			mIncharge = elem->get<std::string>("incharge");
		}

		if (elem->has("full") && ResourceManager::getInstance()->fileExists(elem->get<std::string>("full")))
			mFull = elem->get<std::string>("full");

		if (elem->has("at75") && ResourceManager::getInstance()->fileExists(elem->get<std::string>("at75")))
			mAt75 = elem->get<std::string>("at75");

		if (elem->has("at50") && ResourceManager::getInstance()->fileExists(elem->get<std::string>("at50")))
			mAt50 = elem->get<std::string>("at50");

		if (elem->has("at25") && ResourceManager::getInstance()->fileExists(elem->get<std::string>("at25")))
			mAt25 = elem->get<std::string>("at25");

		if (elem->has("empty") && ResourceManager::getInstance()->fileExists(elem->get<std::string>("empty")))
			mEmpty = elem->get<std::string>("empty");
	}

	if (properties & COLOR)
	{
		if (elem->has("color"))
			setColorShift(elem->get<unsigned int>("color"));

		if (elem->has("textColor"))
		{
			mTextColor = elem->get<unsigned int>("textColor");
			mHasTextColor = true;
		}

		if (elem->has("activityColor"))
			setActivityColor(elem->get<unsigned int>("activityColor"));

		if (elem->has("hotkeyColor"))
			setHotkeyColor(elem->get<unsigned int>("hotkeyColor"));

		if (elem->has("itemSpacing"))
			setSpacing(elem->get<float>("itemSpacing") * Renderer::getScreenWidth());
	}

	if (properties & ALIGNMENT)
	{
		if (elem->has("horizontalAlignment"))
		{
			std::string str = elem->get<std::string>("horizontalAlignment");
			if (str == "left")
				setHorizontalAlignment(ALIGN_LEFT);
			else if (str == "right")
				setHorizontalAlignment(ALIGN_RIGHT);
			else
				setHorizontalAlignment(ALIGN_CENTER);
		}
	}

	onSizeChanged();
}

// ---------------------------------------------------------------------------
// MaximotOS: estado de red leido directo del kernel (sin procesos, sin daemon).
//   0 = ninguna interfaz conectada (no se dibuja icono)
//   1 = hay cable/interfaz pero no hay internet
//   2 = hay internet
// La prueba de internet solo corre si existe una ruta por defecto (p. ej. la PC
// comparte internet por el cable): conexion TCP sin datos a un DNS publico,
// en un hilo aparte, a lo mucho cada 15 s y compartida por todos los indicadores.
// ---------------------------------------------------------------------------
namespace MaximotRed
{
	static std::atomic<int>  sInternet(0);
	static std::atomic<bool> sProbando(false);
	static std::chrono::steady_clock::time_point sUltimaPrueba;
	static bool sPrimera = true;

	static bool interfazArriba(const std::string& nombre)
	{
		std::string st = Utils::String::trim(Utils::FileSystem::readAllText("/sys/class/net/" + nombre + "/operstate"));
		return st == "up" || st == "unknown";
	}

	static bool hayInterfaz()
	{
		DIR* d = opendir("/sys/class/net");
		if (d == nullptr)
			return false;
		bool hay = false;
		while (struct dirent* e = readdir(d))
		{
			std::string n = e->d_name;
			if (n == "." || n == ".." || n == "lo")
				continue;
			if (interfazArriba(n)) { hay = true; break; }
		}
		closedir(d);
		return hay;
	}

	static bool hayRutaPorDefecto()
	{
		FILE* f = fopen("/proc/net/route", "r");
		if (f == nullptr)
			return false;
		char linea[256];
		bool hay = false;
		if (fgets(linea, sizeof(linea), f) != nullptr) // encabezado
		{
			while (fgets(linea, sizeof(linea), f) != nullptr)
			{
				char iface[64]; unsigned long dest = 1, gw = 0; unsigned int flags = 0;
				if (sscanf(linea, "%63s %lx %lx %x", iface, &dest, &gw, &flags) == 4 && dest == 0 && (flags & 0x1) && interfazArriba(iface))
				{
					hay = true;
					break;
				}
			}
		}
		fclose(f);
		return hay;
	}

	static bool conectaA(const char* ip)
	{
		int s = socket(AF_INET, SOCK_STREAM, 0);
		if (s < 0)
			return false;
		fcntl(s, F_SETFL, fcntl(s, F_GETFL, 0) | O_NONBLOCK);
		struct sockaddr_in a;
		memset(&a, 0, sizeof(a));
		a.sin_family = AF_INET;
		a.sin_port = htons(53);
		inet_pton(AF_INET, ip, &a.sin_addr);
		bool ok = false;
		int r = connect(s, (struct sockaddr*)&a, sizeof(a));
		if (r == 0)
			ok = true;
		else if (errno == EINPROGRESS)
		{
			struct pollfd p = { s, POLLOUT, 0 };
			if (poll(&p, 1, 2500) == 1)
			{
				int err = 0; socklen_t len = sizeof(err);
				ok = getsockopt(s, SOL_SOCKET, SO_ERROR, &err, &len) == 0 && err == 0;
			}
		}
		close(s);
		return ok;
	}

	static void probar()
	{
		auto ahora = std::chrono::steady_clock::now();
		if (sProbando.load())
			return;
		if (!sPrimera && ahora - sUltimaPrueba < std::chrono::seconds(15))
			return;
		sPrimera = false;
		sUltimaPrueba = ahora;
		sProbando = true;
		std::thread([] {
			bool ok = conectaA("1.1.1.1") || conectaA("8.8.8.8");
			sInternet = ok ? 1 : 0;
			sProbando = false;
		}).detach();
	}

	static int estado()
	{
		if (!hayInterfaz())
		{
			sInternet = 0;
			return 0;
		}
		if (!hayRutaPorDefecto())
		{
			sInternet = 0;
			return 1;
		}
		probar();
		return sInternet.load() == 1 ? 2 : 1;
	}
}

void ControllerActivityComponent::updateNetworkInfo()
{
	// MaximotOS: lectura directa (ver MaximotRed). Se ignora /tmp/es-wifi-state:
	// el daemon que lo escribia solo entiende wlan0 y la consola no tiene WiFi.
	mNetworkState = MaximotRed::estado();
	mNetworkConnected = (mNetworkState >= 2);
}

#if 0 // MaximotOS: version original, se conserva como referencia
void ControllerActivityComponent::updateNetworkInfo()
{
	// Read state written by es-status-daemon (microseconds, no shell exec)
	FILE* f = fopen("/tmp/es-wifi-state", "r");
	if (f) {
		int state = -1;
		int rd = fscanf(f, "%d", &state);
		fclose(f);
		if (rd == 1 && state >= 0 && state <= 4) {
			mNetworkState = state;
			mNetworkConnected = (state >= 2);
		}
		return;
	}
	// Fallback: shell exec rate-limited to every 30s to avoid CPU hog
	static int fallbackTimer = 30000; // force first check
	fallbackTimer += UPDATE_NETWORK_DELAY;
	if (fallbackTimer >= 30000) {
		fallbackTimer = 0;
		std::string nmcliStatus = getShOutput("nmcli -t -f DEVICE,STATE dev 2>/dev/null | grep -E '^wlan.*:connected$'");
		if (nmcliStatus.find("connected") != std::string::npos)
			{ mNetworkConnected = true; mNetworkState = 2; }
		else
			{ mNetworkConnected = false; mNetworkState = 1; }
	}
}
#endif


void ControllerActivityComponent::updateBluetoothInfo()
{
	// MaximotOS: sin adaptador Bluetooth no hay nada que revisar (ni procesos, ni icono)
	if (!mHasBluetoothHardware)
	{
		mBluetoothState = -1;
		return;
	}

	// Read state written by es-status-daemon (microseconds, no shell exec)
	FILE* f = fopen("/tmp/es-bt-state", "r");
	if (f) {
		int state = -1;
		int rd = fscanf(f, "%d", &state);
		fclose(f);
		if (rd == 1 && state >= 0 && state <= 2) {
			mBluetoothState = state;
		}
		return;
	}
	// Fallback: shell exec rate-limited to every 30s to avoid CPU hog
	static int fallbackTimer = 30000; // force first check
	fallbackTimer += UPDATE_BLUETOOTH_DELAY;
	if (fallbackTimer >= 30000) {
		fallbackTimer = 0;
		std::string svc = getShOutput("systemctl is-active bluetooth 2>/dev/null");
		mBluetoothState = (svc.find("active") != std::string::npos) ? 1 : 0;
	}
}

void ControllerActivityComponent::updateBatteryInfo()
{
	//if (Settings::getInstance()->getString("ShowBattery").empty() || (mView & BATTERY) == 0)
    if (!Settings::getInstance()->getBool("ShowBatteryIndicator") || Settings::getInstance()->getString("ShowBattery").empty() || (mView & BATTERY) == 0)
	{
		mBatteryInfo.hasBattery = false;
		return;
	}

	BatteryInformation info = queryBatteryInformation(false);

	if (info.hasBattery == mBatteryInfo.hasBattery && info.isCharging == mBatteryInfo.isCharging && info.level == mBatteryInfo.level)
		return;

	if (mBatteryInfo.level != info.level)
	{
		mBatteryFont = nullptr;
		mBatteryText = nullptr;
	}

	if (mBatteryInfo.hasBattery != info.hasBattery || mBatteryInfo.isCharging != info.isCharging)
	{
		mBatteryImage = nullptr;
		mCurrentBatteryTexture = "";
	}

	mBatteryInfo = info;

	// Notify callback about battery state change
	if (mBatteryStateCallback && mBatteryInfo.hasBattery)
	{
		mBatteryStateCallback(mBatteryInfo.level, mBatteryInfo.isCharging);
	}

	if (mBatteryInfo.hasBattery)
	{
		std::string txName = mIncharge;

		// MaximotOS: escala verde -> rojo; con cargador conectado siempre el rayo
		if (mBatteryInfo.isCharging && !mIncharge.empty())
			txName = mIncharge;
		else if (mBatteryInfo.level > 80 && !mFull.empty())
			txName = mFull;
		else if (mBatteryInfo.level > 60 && !mAt75.empty())
			txName = mAt75;
		else if (mBatteryInfo.level > 40 && !mAt50.empty())
			txName = mAt50;
		else if (mBatteryInfo.level > 20 && !mAt25.empty())
			txName = mAt25;
		else
			txName = mEmpty;
		/* original:
		else if (mBatteryInfo.level > 75 && !mFull.empty()) txName = mFull;
		else if (mBatteryInfo.level > 50 && !mAt75.empty()) txName = mAt75;
		else if (mBatteryInfo.level > 25 && !mAt50.empty()) txName = mAt50;
		else if (mBatteryInfo.level > 5 && !mAt25.empty()) txName = mAt25;
		*/

		if (mCurrentBatteryTexture != txName)
		{
			mCurrentBatteryTexture = txName;

			if (mCurrentBatteryTexture.empty())
				mBatteryImage = nullptr;
			else
				mBatteryImage = TextureResource::get(mCurrentBatteryTexture, false, true);
		}
	}
}

Vector2f ControllerActivityComponent::getTextureSize(std::shared_ptr<TextureResource> texture)
{
	if (texture == nullptr)
		return Vector2f::Zero();

	auto imageSize = texture->getSourceImageSize();
	if (imageSize.x() == 0 || imageSize.y() == 0)
		return Vector2f::Zero();

	auto mTargetSize = mSize;
	auto textureSize = imageSize;

	Vector2f resizeScale((mTargetSize.x() / imageSize.x()), (mTargetSize.y() / imageSize.y()));
	if (resizeScale.x() < resizeScale.y())
	{
		imageSize[0] *= resizeScale.x();
		imageSize[1] = Math::min(Math::round(imageSize[1] *= resizeScale.x()), mTargetSize.y());
	}
	else
	{
		imageSize[1] = Math::round(imageSize[1] * resizeScale.y());
		imageSize[0] = Math::min((imageSize[1] / textureSize.y()) * textureSize.x(), mTargetSize.x());
	}

	return imageSize;
}

int ControllerActivityComponent::renderTexture(float x, float w, std::shared_ptr<TextureResource> texture, unsigned int color)
{
	if (!texture->bind())
		return 0;

	auto sz = getTextureSize(texture);
	if (sz.x() == 0 || sz.y() == 0)
		return 0;

	const unsigned int clr = Renderer::convertColor(color);

	float top = mSize.y() / 2.0f - sz.y() / 2.0f;
	float left = x + w / 2.0f - sz.x() / 2.0f;

	Renderer::Vertex vertices[4];

	vertices[0] = { { left, top },{ 0.0f, 1.0f }, clr };
	vertices[1] = { { left, sz.y() },{ 0.0f, 0.0f }, clr };
	vertices[2] = { { left + sz.x(), top },{ 1.0f, 1.0f }, clr };
	vertices[3] = { { left + sz.x(), sz.y() },{ 1.0f, 0.0f }, clr };

	Renderer::drawTriangleStrips(&vertices[0], 4);
	Renderer::bindTexture(0);

	return w + mSpacing;
}
