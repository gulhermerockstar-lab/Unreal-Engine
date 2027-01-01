// Cria por codigo todos os materiais do jogo em /Game/Gerado/Materials.
// A aparencia e a dos shaders do jogo original (Assets/RallyCar/Shaders), reescrita para o renderizador Mobile:
// cada material tem um no Custom com o HLSL e poucas leituras de textura.
#include "RallyMaterials.h"

#include "AssetRegistry/AssetRegistryModule.h"
#include "Engine/Texture2D.h"
#include "Materials/Material.h"
#include "Materials/MaterialExpressionAppendVector.h"
#include "Materials/MaterialExpressionCameraVectorWS.h"
#include "Materials/MaterialExpressionCollectionParameter.h"
#include "Materials/MaterialExpressionCustom.h"
#include "Materials/MaterialExpressionPerInstanceCustomData.h"
#include "Materials/MaterialExpressionPreSkinnedNormal.h"
#include "Materials/MaterialExpressionPreSkinnedPosition.h"
#include "Materials/MaterialExpressionScalarParameter.h"
#include "Materials/MaterialExpressionTextureCoordinate.h"
#include "Materials/MaterialExpressionTextureObjectParameter.h"
#include "Materials/MaterialExpressionTime.h"
#include "Materials/MaterialExpressionTruncateLWC.h"
#include "Materials/MaterialExpressionVectorParameter.h"
#include "Materials/MaterialExpressionVertexColor.h"
#include "Materials/MaterialExpressionVertexInterpolator.h"
#include "Materials/MaterialExpressionVertexNormalWS.h"
#include "Materials/MaterialExpressionWorldPosition.h"
#include "Materials/MaterialParameterCollection.h"
#include "MaterialEditingLibrary.h"
#include "Misc/PackageName.h"
#include "UObject/Package.h"
#include "UObject/SavePackage.h"

DEFINE_LOG_CATEGORY_STATIC(LogRallyMaterials, Log, All);

namespace
{
const TCHAR* Folder = TEXT("/Game/Gerado/Materials/");

template <class T>
T* NewAsset(const FString& Name)
{
	const FString Path = FString(Folder) + Name;
	UPackage* Package = CreatePackage(*Path);
	Package->FullyLoad();
	T* Asset = FindObject<T>(Package, *Name);
	if (!Asset)
	{
		Asset = NewObject<T>(Package, *Name, RF_Public | RF_Standalone | RF_Transactional);
		FAssetRegistryModule::AssetCreated(Asset);
	}
	Package->MarkPackageDirty();
	return Asset;
}

bool SaveAsset(UObject* Asset)
{
	UPackage* Package = Asset->GetOutermost();
	FSavePackageArgs Args;
	Args.TopLevelFlags = RF_Public | RF_Standalone;
	const FString File = FPackageName::LongPackageNameToFilename(Package->GetName(), FPackageName::GetAssetPackageExtension());
	const bool bSaved = UPackage::SavePackage(Package, Asset, *File, Args);
	if (!bSaved) UE_LOG(LogRallyMaterials, Error, TEXT("Nao foi possivel gravar %s"), *File);
	return bSaved;
}

/** Relevos, ruidos e ceus guardam numeros, nao cores: a placa nao pode converter de sRGB. */
bool IsData(const FString& Name)
{
	return Name.EndsWith(TEXT("Relevo")) || Name.StartsWith(TEXT("Ceu_")) || Name == TEXT("Neve") || Name == TEXT("Gelo") || Name == TEXT("Rocha") || Name == TEXT("Parede");
}

/** Textura importada, com os ajustes que os shaders esperam; se a exportacao nao trouxe, usa a branca da engine e avisa. */
UTexture2D* FindTexture(const TCHAR* Name)
{
	const FString Path = FString::Printf(TEXT("/Game/Gerado/Textures/%s.%s"), Name, Name);
	if (UTexture2D* T = LoadObject<UTexture2D>(nullptr, *Path, nullptr, LOAD_NoWarn | LOAD_Quiet))
	{
		const bool bColor = !IsData(Name), bSky = FString(Name).StartsWith(TEXT("Ceu_"));
		const TextureAddress Down = bSky ? TA_Clamp : T->AddressY;
		if (bool(T->SRGB) != bColor || T->CompressionSettings != TC_Default || T->AddressY != Down)
		{
			T->Modify();
			T->SRGB = bColor;
			T->CompressionSettings = TC_Default;
			T->AddressY = Down;
			T->PostEditChange();
			SaveAsset(T);
		}
		return T;
	}
	UE_LOG(LogRallyMaterials, Warning, TEXT("Textura ausente: %s"), *Path);
	return LoadObject<UTexture2D>(nullptr, TEXT("/Engine/EngineResources/WhiteSquareTexture.WhiteSquareTexture"));
}

UMaterialParameterCollection* Globals = nullptr;

void BuildGlobals()
{
	Globals = NewAsset<UMaterialParameterCollection>(TEXT("MPC_Clima"));
	auto Scalar = [](const TCHAR* Name, float Default)
	{
		if (Globals->GetScalarParameterByName(Name)) return;
		FCollectionScalarParameter P;
		P.ParameterName = Name;
		P.DefaultValue = Default;
		Globals->ScalarParameters.Add(P);
	};
	auto Vector = [](const TCHAR* Name, const FLinearColor& Default)
	{
		if (Globals->GetVectorParameterByName(Name)) return;
		FCollectionVectorParameter P;
		P.ParameterName = Name;
		P.DefaultValue = Default;
		Globals->VectorParameters.Add(P);
	};
	// Mesmos nomes em ARallyWorld::PushGlobals.
	Scalar(TEXT("Chuva"), 0.f);   // pingos caindo agora
	Scalar(TEXT("Umido"), 0.f);   // superficies molhadas
	Scalar(TEXT("Pocas"), 0.f);   // agua parada
	Scalar(TEXT("Noite"), 0.f);
	Scalar(TEXT("Neve"), 0.f);    // flocos caindo
	Scalar(TEXT("Vento"), 1.f);
	Vector(TEXT("Sol"), FLinearColor(0.f, 0.f, 1.f, 0.f));          // direcao para o sol ou a lua, eixos da Unreal
	Vector(TEXT("LuzAmbiente"), FLinearColor(0.7f, 0.7f, 0.8f, 1.f)); // luz media nas particulas
	Globals->PostEditChange();
	SaveAsset(Globals);
}

/** Monta um material em volta de nos Custom. */
class FBuilder
{
public:
	explicit FBuilder(const FString& Name)
	{
		Material = NewAsset<UMaterial>(Name);
		UMaterialEditingLibrary::DeleteAllMaterialExpressions(Material);
		Material->bTangentSpaceNormal = false; // as normais saem prontas, no espaco do mundo
	}

	template <class T>
	T* Node()
	{
		Y += 90;
		return CastChecked<T>(UMaterialEditingLibrary::CreateMaterialExpression(Material, T::StaticClass(), -900, Y));
	}

	struct FPin { FName Name; UMaterialExpression* From; int32 Output; };

	FPin Scalar(const TCHAR* Name, float Default)
	{
		auto* E = Node<UMaterialExpressionScalarParameter>();
		E->ParameterName = Name;
		E->DefaultValue = Default;
		return {Name, E, 0};
	}
	FPin Vector(const TCHAR* Name, const FLinearColor& Default)
	{
		auto* E = Node<UMaterialExpressionVectorParameter>();
		E->ParameterName = Name;
		E->DefaultValue = Default;
		// A saida 0 e so RGB: junta o alfa (saida 4) para o codigo receber as quatro.
		auto* Four = Node<UMaterialExpressionAppendVector>();
		Four->A.Connect(0, E);
		Four->B.Connect(4, E);
		return {Name, Four, 0};
	}
	FPin Texture(const TCHAR* Name, const TCHAR* Asset)
	{
		auto* E = Node<UMaterialExpressionTextureObjectParameter>();
		E->ParameterName = Name;
		E->Texture = FindTexture(Asset);
		E->SamplerType = UMaterialExpressionTextureBase::GetSamplerTypeForTexture(E->Texture);
		return {Name, E, 0};
	}
	FPin Global(const TCHAR* Name)
	{
		auto* E = Node<UMaterialExpressionCollectionParameter>();
		E->Collection = Globals;
		E->ParameterName = Name;
		E->ParameterId = Globals->GetParameterId(Name);
		return {Name, E, 0};
	}
	FPin Uv(const TCHAR* Name, int32 Channel)
	{
		auto* E = Node<UMaterialExpressionTextureCoordinate>();
		E->CoordinateIndex = Channel;
		return {Name, E, 0};
	}
	FPin Time() { return {TEXT("Tempo"), Node<UMaterialExpressionTime>(), 0}; }
	/** A posicao do mundo vem em duas partes (LWC); os mapas cabem em um float com folga. */
	FPin World()
	{
		auto* Wide = Node<UMaterialExpressionWorldPosition>();
		auto* Plain = Node<UMaterialExpressionTruncateLWC>();
		Plain->Input.Connect(0, Wide);
		return {TEXT("Mundo"), Plain, 0};
	}
	FPin Normal() { return {TEXT("NormalM"), Node<UMaterialExpressionVertexNormalWS>(), 0}; }
	FPin View() { return {TEXT("Olho"), Node<UMaterialExpressionCameraVectorWS>(), 0}; }
	FPin Instance(const TCHAR* Name, int32 Index)
	{
		auto* E = Node<UMaterialExpressionPerInstanceCustomData>();
		E->DataIndex = Index;
		E->ConstDefaultValue = 1.f;
		return {Name, E, 0};
	}
	/** Cor do vertice: "Cor" (RGB) e "Alfa". */
	TArray<FPin> Color()
	{
		auto* E = Node<UMaterialExpressionVertexColor>();
		return {{TEXT("Cor"), E, 0}, {TEXT("Alfa"), E, 4}};
	}
	/** Posicao e normal de fabrica, no espaco da malha: nao mudam quando a lataria amassa. */
	TArray<FPin> Local(bool bPixel)
	{
		UMaterialExpression* P = Node<UMaterialExpressionPreSkinnedPosition>();
		UMaterialExpression* N = Node<UMaterialExpressionPreSkinnedNormal>();
		if (bPixel)
		{
			auto* Ip = Node<UMaterialExpressionVertexInterpolator>();
			Ip->Input.Connect(0, P);
			auto* In = Node<UMaterialExpressionVertexInterpolator>();
			In->Input.Connect(0, N);
			P = Ip;
			N = In;
		}
		return {{TEXT("Local"), P, 0}, {TEXT("NormalL"), N, 0}};
	}

	struct FOut { const TCHAR* Name; ECustomMaterialOutputType Type; EMaterialProperty Property; };

	/** O valor devolvido pelo codigo vai para "Main"; os outros sao variaveis de saida com o nome dado. */
	void Code(const FString& Hlsl, ECustomMaterialOutputType Type, EMaterialProperty Main, const TArray<FOut>& Outs, const TArray<FPin>& Pins, const TArray<FString>& Defines = {})
	{
		auto* C = Node<UMaterialExpressionCustom>();
		C->MaterialExpressionEditorX = -300;
		C->Description = Material->GetName();
		C->Code = Hlsl;
		C->OutputType = Type;
		C->Inputs.Reset();
		for (const FPin& P : Pins)
		{
			FCustomInput In;
			In.InputName = P.Name;
			In.Input.Connect(P.Output, P.From);
			C->Inputs.Add(In);
		}
		for (const FString& D : Defines)
		{
			FCustomDefine Define;
			Define.DefineName = D;
			Define.DefineValue = TEXT("1");
			C->AdditionalDefines.Add(Define);
		}
		// O mesmo que UMaterialExpressionCustom::RebuildOutputs, que o modulo Engine nao exporta.
		C->AdditionalOutputs.Reset();
		C->Outputs.Reset();
		C->Outputs.Add(FExpressionOutput(Outs.Num() ? TEXT("return") : TEXT("")));
		for (const FOut& O : Outs)
		{
			FCustomOutput Extra;
			Extra.OutputName = O.Name;
			Extra.OutputType = O.Type;
			C->AdditionalOutputs.Add(Extra);
			C->Outputs.Add(FExpressionOutput(O.Name));
		}
		C->bShowOutputNameOnPin = Outs.Num() > 0;
		Plug(Main, C, 0);
		for (int32 I = 0; I < Outs.Num(); ++I) Plug(Outs[I].Property, C, I + 1);
	}

	void Finish(bool bInstanced)
	{
		bool bRecompile = false;
		if (bInstanced) Material->SetMaterialUsage(bRecompile, MATUSAGE_InstancedStaticMeshes);
		Material->PreEditChange(nullptr);
		Material->PostEditChange();
		SaveAsset(Material);
		UE_LOG(LogRallyMaterials, Display, TEXT("Material %s"), *Material->GetName());
	}

	UMaterial* Material = nullptr;

private:
	void Plug(EMaterialProperty Property, UMaterialExpression* From, int32 Output)
	{
		if (FExpressionInput* In = Material->GetExpressionInputForProperty(Property)) In->Connect(Output, From);
		else UE_LOG(LogRallyMaterials, Error, TEXT("%s: propriedade %d sem entrada"), *Material->GetName(), int32(Property));
	}
	int32 Y = 0;
};

using FPin = FBuilder::FPin;
using FOut = FBuilder::FOut;

TArray<FPin> Join(std::initializer_list<TArray<FPin>> Lists)
{
	TArray<FPin> All;
	for (const TArray<FPin>& L : Lists) All.Append(L);
	return All;
}

const FOut Rough{TEXT("Aspero"), CMOT_Float1, MP_Roughness};
const FOut Metal{TEXT("Metalico"), CMOT_Float1, MP_Metallic};
const FOut NormalOut{TEXT("NormalS"), CMOT_Float3, MP_Normal};
const FOut Occlusion{TEXT("Oclusao"), CMOT_Float1, MP_AmbientOcclusion};
const FOut Glow{TEXT("Luz"), CMOT_Float3, MP_EmissiveColor};
const FOut Mask{TEXT("Recorte"), CMOT_Float1, MP_OpacityMask};

// Funcoes comuns: o no Custom so aceita funcoes dentro de uma struct.
// Eixos do jogo original: nucleo.xyz = unreal.yzx / 100.
const TCHAR* Common = TEXT(R"HLSL(
struct FRally
{
    float Sorte(float2 p) { p = frac(p * float2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return frac((p.x + p.y) * p.x * 43.7); }
    float Mancha(float2 p)
    {
        float2 c = floor(p), f = p - c;
        f = f * f * (3.0 - 2.0 * f);
        return lerp(lerp(Sorte(c), Sorte(c + float2(1, 0)), f.x), lerp(Sorte(c + float2(0, 1)), Sorte(c + 1.0), f.x), f.y);
    }
    float Caixa(float2 f, float2 meio, float2 metade, float2 w) { float2 d = (metade - abs(f - meio)) / w + 0.5; return saturate(d.x) * saturate(d.y); }
    float Linha(float d, float meia, float w) { return saturate((meia - abs(d)) / w + 0.5); }
} R;
)HLSL");

// Peca quebrada: o numero dela vem em uv1.x e o estado em uma textura pequena. Some encolhendo para um ponto, sem gastar pixels.
const TCHAR* BrokenCode = TEXT(R"HLSL(
float numero = floor(Peca.x + 0.5);
if (numero < 1.0) return float3(0, 0, 0);
float2 casa = (float2(fmod(numero, 128.0), floor(numero / 128.0)) + 0.5) / 128.0;
return float3(0, 0, -20000.0) * step(0.5, Quebradas.SampleLevel(QuebradasSampler, casa, 0).r);
)HLSL");

void AddBroken(FBuilder& B)
{
	// Nada quebrado ate o jogo trocar a textura: o padrao e preto.
	auto* E = B.Node<UMaterialExpressionTextureObjectParameter>();
	E->ParameterName = TEXT("Quebradas");
	E->Texture = LoadObject<UTexture2D>(nullptr, TEXT("/Engine/EngineResources/Black.Black"));
	E->SamplerType = UMaterialExpressionTextureBase::GetSamplerTypeForTexture(E->Texture);
	B.Code(BrokenCode, CMOT_Float3, MP_WorldPositionOffset, {}, {B.Uv(TEXT("Peca"), 1), {TEXT("Quebradas"), E, 0}});
}

// ------------------------------------------------------------ carro
// uv0 = (quanto recebe a pintura: 0 propria, 1 tinta, 2 cor da roda; codigo do material 0 a 13).
const TCHAR* CarHelpers = TEXT(R"HLSL(
struct FCarro
{
    float4 C0, C1, Col; float4 Por, Tam;
    float Lado(float d) { return saturate(d / (fwidth(d) + 0.002) + 0.5); }
    float Faixa(float d, float meia) { return saturate((meia - abs(d)) / (fwidth(d) + 0.002) + 0.5); }
    float Sorte(float2 p) { p = frac(p * float2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return frac((p.x + p.y) * p.x * 43.7); }
    float Adesivo(float n, float3 p, float cima)
    {
        float x = abs(p.x), raio = p.z * 0.8 + p.y * 1.3;
        if (n < 0.5) return 0.0;
        if (n < 1.5) return Faixa(x - 0.20, 0.10) * cima;
        if (n < 2.5) return max(Faixa(raio - 0.62, 0.16), max(Faixa(raio - 0.28, 0.08), Faixa(raio - 0.08, 0.035))) * (1.0 - cima * 0.999);
        if (n < 3.5) return Lado(0.62 + 0.10 * p.z - p.y);
        if (n < 4.5) { float2 q = floor(float2(cima > 0.5 ? p.x : p.y, p.z) / 0.14); return frac((q.x + q.y) * 0.5) * 2.0 * Lado(-0.95 - p.z); }
        if (n < 5.5)
        {
            float c1 = lerp(p.y * 11.0, x * 9.0 + 0.6, cima > 0.5 ? 1.0 : 0.0) + 0.55 * sin(p.z * 4.2);
            float lingua = 1.0 - abs(sin(c1)), menor = 1.0 - abs(sin(c1 * 2.0 + 0.9));
            return Lado(p.z - 1.55 + 1.30 * lingua * lingua * (0.75 + 0.25 * sin(c1 * 0.63 + 1.0)) + 0.35 * menor * menor);
        }
        return step(0.60, Sorte(floor(float2(p.z, p.y + p.x * 0.9) / 0.17) + 7.0));
    }
    float Janela(float2 p, float2 de, float2 ate, float r)
    {
        float2 q = abs(p - (de + ate) * 0.5) - (ate - de) * 0.5 + r;
        return r - length(max(q, 0.0)) - min(max(q.x, q.y), 0.0);
    }
    // x = vidro (positivo dentro), y = moldura preta.
    float2 Vidros(float3 p)
    {
        float t = saturate((p.y - C0.w) / max(C1.w - C0.w, 0.01)), x = abs(p.x);
        float frente = lerp(C0.x, C1.x, t * (0.72 + 0.28 * t)), tras = lerp(C0.y, C1.y, t * sqrt(t)), largura = lerp(C0.z, C1.z, pow(t, 1.25));
        float baixo = C0.w + 0.060, alto = C1.w - 0.055, r = Col.w, meio = (frente + tras) * 0.5;
        float2 v;
        v.x = Janela(float2(x, p.y), float2(-1.0, baixo - (p.z > meio ? 0.03 : 0.0)), float2(largura * (p.z > meio ? 0.885 : 0.84), alto + 0.01), r);
        v.y = v.x + 0.022;
        if (x > largura * 0.90 && p.z < frente - 0.05 && p.z > tras + 0.05)
        {
            float zf = frente - 0.15, zt = tras + Col.x, a = Col.y;
            float lado = max(Janela(p.zy, float2(a + 0.030, baixo), float2(zf, alto), r), Janela(p.zy, float2(zt, baixo), float2(a - 0.030, alto), r));
            if (Col.z > -50.0) lado = max(min(lado, abs(p.z - Col.z) - 0.035), -1.0);
            v = float2(lado, Janela(p.zy, float2(zt - 0.02, baixo - 0.02), float2(zf + 0.02, alto + 0.02), r + 0.02));
        }
        return v;
    }
    float Vao(float d) { float w = fwidth(d) + 0.0004; return saturate((0.0030 - abs(d)) / w + 0.5) * saturate(0.0075 / w); }
    float Vaos(float3 p, float3 n)
    {
        float x = abs(p.x), inclina = (p.y - C0.w) * 0.10;
        float lado = step(0.55, abs(n.x)), cima = step(0.60, n.y) * step(p.y, C0.w + 0.10);
        float altura = step(Por.w, p.y), zf = p.z - Por.x - inclina, zc = p.z - Por.y, zt = p.z - Por.z;
        float v = lado * altura * max(Vao(zf), Vao(zc));
        if (Por.z > -50.0) v = max(v, lado * altura * Vao(zt - 0.25 * max(0.0, p.y - C0.w + 0.25)));
        float fim = Por.z > -50.0 ? zt : zc;
        v = max(v, lado * step(0.0, fim) * step(zf, 0.0) * Vao(p.y - Por.w));
        float meia = Tam.w - 0.10 * saturate((p.z - Tam.y) / max(Tam.x - Tam.y, 0.01));
        v = max(v, cima * step(Tam.y, p.z) * step(p.z, Tam.x) * Vao(x - meia));
        v = max(v, step(0.2, n.y) * step(x, meia) * Vao(p.z - Tam.x + 0.10 * x * x));
        v = max(v, cima * step(p.z, Tam.z) * Vao(x - Tam.w * 0.90));
        return v;
    }
} K;
K.C0 = Cabine0; K.C1 = Cabine1; K.Col = Colunas; K.Por = Portas; K.Tam = Tampas;
float3 Tom = pow(max(Cor, 0.0001), 2.2); // a cor do vertice vem em sRGB; nos farois, lanternas e mostradores ela e uma coordenada
float3 p = Local.yzx * 0.01, n = normalize(NormalL.yzx), N = normalize(NormalM);
float tipo = floor(Uv.y + 0.5), ndv = saturate(dot(N, Olho));
NormalS = N; Oclusao = Alfa; Luz = 0.0; Metalico = 0.0; Aspero = 0.6;
)HLSL");

const TCHAR* CarBody = TEXT(R"HLSL(
float pintura = step(tipo, 0.5), vidro = step(abs(tipo - 1.0), 0.5), metal = step(abs(tipo - 3.0), 0.5), farol = step(abs(tipo - 4.0), 0.5), freio = step(abs(tipo - 5.0), 0.5), grade = step(abs(tipo - 7.0), 0.5);
float3 tinta = lerp(Pintura.rgb, CorAdesivo.rgb, K.Adesivo(floor(Adesivo + 0.5), p, smoothstep(0.45, 0.62, abs(n.y)))) * 1.15;
float3 cor = Tom * (Uv.x > 1.5 ? CorRoda.rgb : lerp(float3(1, 1, 1), tinta, saturate(Uv.x)));
float vao = 0.0;
// Estrago perto de cada batida, medido na posicao de fabrica.
float dano = 0.0;
dano = max(dano, Empurrao0.w * saturate(1.3 - length(Local - Amassado0.xyz) / max(Amassado0.w, 1.0)));
dano = max(dano, Empurrao1.w * saturate(1.3 - length(Local - Amassado1.xyz) / max(Amassado1.w, 1.0)));
dano = max(dano, Empurrao2.w * saturate(1.3 - length(Local - Amassado2.xyz) / max(Amassado2.w, 1.0)));
dano = saturate(max(dano, Empurrao3.w * saturate(1.3 - length(Local - Amassado3.xyz) / max(Amassado3.w, 1.0))) * 0.06);
if (abs(tipo - 8.0) < 0.5)
{
    // Cabine: chapa pintada com as janelas desenhadas por conta; a borda fica lisa em qualquer distancia.
    float2 v = K.Vidros(p);
    vidro = saturate(v.x / (fwidth(v.x) + 0.0005) + 0.5);
    float moldura = saturate(v.y / (fwidth(v.y) + 0.0005) + 0.5) * (1.0 - vidro);
    pintura = 1.0 - max(vidro, moldura);
    cor = lerp(cor, float3(0.012, 0.012, 0.013), moldura);
}
else if (grade > 0.5)
{
    float2 g = p.xy * 38.0, a = float2(1.0, 1.732), h = a * 0.5;
    float2 c1 = frac(g / a) * a - h, c2 = frac((g - h) / a) * a - h, c = abs(dot(c1, c1) < dot(c2, c2) ? c1 : c2);
    float borda = 0.5 - max(dot(c, h), c.x), w = fwidth(g.x) + 0.02;
    cor = lerp(float3(0.004, 0.004, 0.005), float3(0.05, 0.05, 0.055), lerp(0.35, 1.0 - saturate((borda - 0.07) / w + 0.5), saturate(1.2 - w * 1.2)));
}
else if (farol > 0.5)
{
    float2 q = Cor.rg;
    if (Uv.x > 0.5)
    {
        float2 c = q * 2.0 - 1.0; float r = length(c);
        cor = lerp(float3(0.32, 0.33, 0.35) * (0.6 + 0.25 * (1.0 + sin(atan2(c.y, c.x) * 14.0)) * step(r, 0.88)), float3(0.10, 0.10, 0.11), step(0.90, r));
        Luz = CorFarol.rgb * Farol * (1.5 * exp(-r * r * 14.0) + 0.22 * (1.0 - r));
        metal = 0.7;
    }
    else
    {
        float2 c = float2(q.x * 3.6, q.y);
        float r = min(length(c - float2(2.05, 0.54)), length(c - float2(1.20, 0.60)) * 1.18), w = fwidth(q.y) + 0.01;
        float anel = saturate((0.035 - abs(r - 0.31)) / w + 0.5), lente = saturate((0.29 - r) / w + 0.5);
        float led = saturate((0.050 - abs(q.y - 0.11)) / w + 0.5) * saturate((q.x - 0.06) * 14.0) * saturate((0.97 - q.x) * 20.0);
        cor = lerp(float3(0.03, 0.03, 0.034), float3(0.45, 0.46, 0.48), anel);
        Luz = CorFarol.rgb * Farol * (lente * (0.10 + 1.7 * exp(-r * r * 22.0)) + led * 0.95);
        metal = 0.5 * anel;
    }
}
else if (freio > 0.5)
{
    float2 q = Cor.rg, m = min(q, 1.0 - q);
    float e = min(m.x * 3.2, m.y), w = fwidth(e) + 0.01;
    float linha = saturate((0.055 - abs(e - 0.17)) / w + 0.5), miolo = saturate((e - 0.30) / w + 0.5), re = miolo * step(q.x, 0.24);
    cor = lerp(float3(0.16, 0.006, 0.006), float3(0.45, 0.45, 0.46), re);
    Luz = float3(1.0, 0.035, 0.02) * (linha * (0.25 + 0.6 * Noite + Freio * 0.55) + miolo * (1.0 - re) * Freio * 0.55) + re * Re * float3(1, 0.97, 0.92);
}
else if (tipo > 10.5) { cor = float3(0.55, 0.56, 0.58); metal = 1.1; }
else if (pintura * Uv.x > 0.5) vao = K.Vaos(p, n);
Luz *= 1.0 - smoothstep(0.35, 0.55, dano);
// Saia preta fosca embaixo.
float saia = pintura * step(0.5, Uv.x) * step(tipo, 0.5) * step(Uv.x, 1.5) * step(0.1, Portas.w) * K.Lado(Portas.w - 0.004 - p.y);
cor = lerp(cor, float3(0.012, 0.012, 0.014), saia) * (1.0 - 0.93 * vao);

float fosca = step(abs(Acabamento - 2.0), 0.5), metalica = step(abs(Acabamento - 1.0), 0.5), perola = step(abs(Acabamento - 3.0), 0.5);
float pele = pintura * saturate(Uv.x) * step(Uv.x, 1.5) * (1.0 - saia), cromo = step(3.5, Acabamento) * pele;
float liso = 0.18 + pintura * (0.14 + 0.28 * saturate(metalica + perola) - 0.02 * fosca) * (1.0 - saia) + vidro * 0.72 + metal * (tipo > 10.5 ? 0.72 : 0.50) + (farol + freio) * 0.60;

// Poeira, lama ou neve: mais embaixo e atras das rodas, com a borda recortada por ruido.
float ruido = Texture2DSample(Ruido, RuidoSampler, p.zy * 0.9 + p.x * 0.3).b;
float baixo = saturate(1.05 - p.y * 1.45) + saturate(-p.z - 1.55) * 0.9;
float suja = smoothstep(1.02 - 0.62 * Sujeira, 1.22 - 0.62 * Sujeira, baixo * 0.62 + 0.35 * Sujeira + (ruido - 0.5) * 0.75) * step(0.01, Sujeira) * (1.0 - max(max(farol, freio), vidro * 0.7));
// Tinta com profundidade, perolada e graos metalicos perto da camera.
cor *= lerp(1.0, lerp(0.62, 1.10, ndv), pele);
float3 virada = cor * 0.45 + cor.gbr * 0.30 + float3(0.10, 0.05, 0.16) * (0.20 + dot(cor, float3(0.3, 0.6, 0.1)));
cor = lerp(cor, virada, perola * pele * smoothstep(0.85, 0.25, ndv) * 0.6);
cor = lerp(cor, cor * 0.55 + 0.42, cromo);
float2 gq = (abs(n.y) > 0.6 ? p.xz : p.zy) * 620.0;
float perto = saturate(1.5 - max(fwidth(gq.x), fwidth(gq.y)) * 0.55), lamina = pele * saturate(metalica + perola * 0.7);
cor *= 1.0 + lamina * ((K.Sorte(floor(gq)) - 0.5) * 0.30 * perto + 0.30 * ndv);
// Arranhado ate o metal nas dobras e vidro trincado.
float gasta = 0.0;
if (dano > 0.02)
{
    float risca = K.Sorte(floor(float2(p.y * 160.0 + p.z * 12.0, p.x * 9.0 + p.z * 5.0)));
    gasta = smoothstep(0.35, 0.75, dano * 0.85 + (risca - 0.5) * 0.55) * pintura;
    cor = lerp(cor, float3(0.20, 0.20, 0.21), gasta * 0.8) * (1.0 - 0.35 * dano * pintura);
    liso = lerp(liso, 0.25, gasta);
}
cor = lerp(cor, float3(0.006, 0.008, 0.010), vidro);
cor = lerp(cor, float3(0.55, 0.60, 0.62), vidro * smoothstep(0.1, 0.5, dano) * step(0.55, K.Sorte(floor(float2(p.z + p.x, p.y) * 14.0))) * 0.6);
cor = lerp(cor, CorSujeira.rgb, suja * 0.88);
cor = lerp(cor, float3(0.03, 0.026, 0.023), Queimado * (1.0 - vidro));
liso = lerp(liso, 0.2, max(suja, Queimado));
liso = lerp(lerp(liso, 0.93, cromo), max(liso, 0.62), Umido * 0.6 * (1.0 - suja));
Metalico = saturate(metal * 0.85 + pele * (metalica * 0.45 + perola * 0.30) + cromo) * (1.0 - suja);
Aspero = clamp(1.0 - liso, 0.04, 1.0);
Oclusao = Alfa * (tipo > 3.5 && tipo < 5.5 ? 1.0 : 0.55 + 0.45 * saturate(p.y * 1.6 + n.y * 0.5 + 0.2));
// Verniz: segunda camada de reflexo so na pintura, no vidro e nas lentes.
Verniz = saturate((pele * (1.0 - fosca) + vidro + farol + freio) * (1.0 - vao) * (1.0 - suja) * (1.0 - 0.85 * gasta) * (1.0 - Queimado));
return max(cor, 0.0);
)HLSL");

// A lataria cede em volta de quatro batidas guardadas. Amassado = centro e raio (cm); Empurrao = direcao e fundura (cm), no espaco do carro.
const TCHAR* DentCode = TEXT(R"HLSL(
struct FD
{
    float Vinco(float x) { x = frac(x); return 1.0 - abs(x * 4.0 - 2.0); }
    float3 Um(float3 q, float4 a, float4 e)
    {
        if (e.w < 0.1) return float3(0, 0, 0);
        float w = saturate(1.0 - length(q - a.xyz) / max(a.w, 1.0));
        w = w * w * (3.0 - 2.0 * w);
        float3 m = q * 0.01;
        float dobra = 0.6 * Vinco(m.y * 3.1 + m.z * 1.7 + m.x * 0.9 + 0.4) + 0.4 * Vinco(m.z * 4.3 - m.y * 1.9 + m.x * 3.7);
        return e.xyz * (e.w * w * (1.0 + 0.35 * dobra)) + float3(0, 0, 1) * (e.w * w * (1.0 - w * 0.6) * 0.2 * dobra);
    }
} D;
float3 d = D.Um(Local, Amassado0, Empurrao0) + D.Um(Local, Amassado1, Empurrao1) + D.Um(Local, Amassado2, Empurrao2) + D.Um(Local, Amassado3, Empurrao3);
d = clamp(d, -46.0, 46.0);
return TransformLocalVectorToWorld(Parameters, d).xyz;
)HLSL");

TArray<FPin> CarShape(FBuilder& B)
{
	return {B.Vector(TEXT("Cabine0"), FLinearColor(1.f, -2.f, 0.76f, 0.9f)), B.Vector(TEXT("Cabine1"), FLinearColor(0.2f, -1.6f, 0.57f, 1.42f)),
		B.Vector(TEXT("Colunas"), FLinearColor(0.36f, -0.4f, -99.f, 0.04f)), B.Vector(TEXT("Portas"), FLinearColor(0.8f, -0.4f, -99.f, 0.34f)),
		B.Vector(TEXT("Tampas"), FLinearColor(2.f, 1.f, -99.f, 0.7f)), B.Vector(TEXT("Pintura"), FLinearColor(0.48f, 0.002f, 0.002f)),
		B.Uv(TEXT("Uv"), 0), B.Normal(), B.View()};
}

TArray<FPin> CarDents(FBuilder& B)
{
	TArray<FPin> P;
	static const TCHAR* const At[] = {TEXT("Amassado0"), TEXT("Amassado1"), TEXT("Amassado2"), TEXT("Amassado3")};
	static const TCHAR* const Into[] = {TEXT("Empurrao0"), TEXT("Empurrao1"), TEXT("Empurrao2"), TEXT("Empurrao3")};
	for (int32 I = 0; I < 4; ++I)
	{
		P.Add(B.Vector(At[I], FLinearColor(0.f, 0.f, 0.f, 1.f)));
		P.Add(B.Vector(Into[I], FLinearColor(0.f, 0.f, 0.f, 0.f)));
	}
	return P;
}

void BuildCar()
{
	FBuilder B(TEXT("M_Carro"));
	B.Material->SetShadingModel(MSM_ClearCoat);
	const TArray<FPin> Dents = CarDents(B);
	B.Code(FString(CarHelpers) + CarBody, CMOT_Float3, MP_BaseColor,
		{Rough, Metal, NormalOut, Occlusion, Glow, {TEXT("Verniz"), CMOT_Float1, MP_CustomData0}},
		Join({CarShape(B), B.Local(true), B.Color(), Dents,
			{B.Vector(TEXT("CorAdesivo"), FLinearColor(0.75f, 0.75f, 0.7f)), B.Vector(TEXT("CorRoda"), FLinearColor(0.26f, 0.13f, 0.02f)),
			 B.Vector(TEXT("CorFarol"), FLinearColor(1.f, 0.93f, 0.79f)), B.Vector(TEXT("CorSujeira"), FLinearColor(0.30f, 0.20f, 0.12f)),
			 B.Scalar(TEXT("Adesivo"), 0.f), B.Scalar(TEXT("Acabamento"), 0.f), B.Scalar(TEXT("Sujeira"), 0.f), B.Scalar(TEXT("Queimado"), 0.f),
			 B.Scalar(TEXT("Farol"), 1.f), B.Scalar(TEXT("Freio"), 0.f), B.Scalar(TEXT("Re"), 0.f),
			 B.Texture(TEXT("Ruido"), TEXT("Neve")), B.Global(TEXT("Umido")), B.Global(TEXT("Noite"))}}));
	FBuilder::FPin Coat = B.Scalar(TEXT("AsperezaDoVerniz"), 0.05f);
	if (FExpressionInput* In = B.Material->GetExpressionInputForProperty(MP_CustomData1)) In->Connect(0, Coat.From);
	B.Code(DentCode, CMOT_Float3, MP_WorldPositionOffset, {}, Join({B.Local(false), Dents}));
	B.Finish(false);
}

// Interior: as mesmas medidas, mas com as janelas recortadas de verdade (tipo 9) e o painel funcionando (tipo 10).
const TCHAR* CabinBody = TEXT(R"HLSL(
Recorte = 1.0;
float3 cor = Tom * lerp(float3(1, 1, 1), Pintura.rgb * 1.15, saturate(Uv.x));
if (tipo < 0.5) Aspero = 0.45;
else if (tipo < 1.5) Aspero = 0.08;
else if (tipo < 2.5) Aspero = 0.62;
else if (tipo < 3.5) { Aspero = 0.28; Metalico = 0.85; }
else if (tipo < 8.5) Aspero = 0.88;
else if (tipo < 9.5)
{
    float v = K.Vidros(p).x;
    Recorte = step(v, 0.0);
    cor = lerp(cor, float3(0.02, 0.02, 0.022), smoothstep(-0.026, -0.020, v));
    Aspero = 0.85;
}
else if (tipo < 10.5)
{
    // Dois relogios: giro a esquerda e velocidade a direita. Painel = giro, velocidade (0 a 1).
    float2 q = float2(Cor.r * 2.627, Cor.g) - float2(0.0, 0.5);
    float e = step(1.3135, q.x), valor = lerp(Painel.x, Painel.y, e);
    float2 c = (q - float2(lerp(0.60, 2.027, e), 0.0)) / 0.47;
    float r = length(c), w = fwidth(r) + 0.006, ang = atan2(c.x, c.y) / 2.27;
    float fora = abs(ang) < 1.02 ? 1.0 : 0.0, passo = abs(frac((ang * 0.5 + 0.5) * 8.0 + 0.5) - 0.5) * r * 0.55;
    float traco = saturate((0.030 - passo) / w + 0.5) * step(0.74, r) * step(r, 0.92) * fora;
    float a = (valor * 2.0 - 1.0) * 2.27, s = sin(a), k = cos(a), ao = c.x * s + c.y * k;
    float agulha = saturate((0.034 - 0.018 * saturate(ao) - abs(c.x * k - c.y * s)) / w + 0.5) * step(-0.20, ao) * step(ao, 0.84);
    float vermelho = step(0.80, ang * 0.5 + 0.5) * (1.0 - e);
    cor = float3(0.016, 0.016, 0.019);
    cor = lerp(cor, lerp(float3(0.9, 0.92, 0.95), float3(0.95, 0.05, 0.03), vermelho), traco);
    cor = lerp(cor, float3(1.0, 0.20, 0.06), agulha);
    Luz = cor * max(traco, agulha) * (0.5 + 0.9 * Noite);
    Aspero = 0.25;
}
else if (tipo < 11.5) { cor = float3(0.5, 0.52, 0.55); Metalico = 1.0; Aspero = 0.05; }
else if (tipo < 12.5) { cor = 0.01; Luz = float3(0.03, 0.10, 0.20) * (0.4 + step(0.92, frac(Cor.r * 7.0)) + step(0.92, frac(Cor.g * 4.0))); Aspero = 0.15; }
else Aspero = 0.66;
// A claridade entra pelas janelas: mais em cima, pouca no piso.
float alto = saturate((p.y - 0.30) / max(0.2, Cabine0.w - 0.30));
Oclusao = Alfa * lerp(0.34, 1.0, alto * alto);
return max(cor, 0.0);
)HLSL");

void BuildCabin()
{
	FBuilder B(TEXT("M_Interior"));
	B.Material->BlendMode = BLEND_Masked;
	B.Code(FString(CarHelpers) + CabinBody, CMOT_Float3, MP_BaseColor, {Rough, Metal, NormalOut, Occlusion, Glow, Mask},
		Join({CarShape(B), B.Local(true), B.Color(), {B.Vector(TEXT("Painel"), FLinearColor(0.f, 0.f, 1.f, 0.f)), B.Global(TEXT("Noite"))}}));
	B.Finish(false);
}

void BuildGlass()
{
	FBuilder B(TEXT("M_Vidro"));
	B.Material->BlendMode = BLEND_Translucent;
	B.Material->TranslucencyLightingMode = TLM_SurfacePerPixelLighting;
	B.Code(TEXT(R"HLSL(
float3 N = normalize(NormalM);
float f = pow(1.0 - saturate(abs(dot(N, Olho))), 5.0);
NormalS = N; Aspero = lerp(0.04, 0.12, Umido); Metalico = 0.0; Opaco = saturate(Fume + 0.75 * f);
return float3(0.006, 0.008, 0.010);
)HLSL"), CMOT_Float3, MP_BaseColor, {Rough, Metal, NormalOut, {TEXT("Opaco"), CMOT_Float1, MP_Opacity}},
		{B.Normal(), B.View(), B.Scalar(TEXT("Fume"), 0.25f), B.Global(TEXT("Umido"))});
	B.Finish(false);
}

// ------------------------------------------------------------ chao e estrada
// Vertice: R = mancha de gelo ou lama, G = oclusao, B = pista batida, A = primeiro chao (1) ou segundo (0). uv0 da estrada = (lateral, distancia) em metros.
// As fotos do Poly Haven foram neutralizadas no original: media 0,25, por isso o "* 4".
const TCHAR* GroundCode = TEXT(R"HLSL(
float3 w3 = Mundo.yzx * 0.01;
float2 p = w3.xz;
float gelo = Cor.r, ao = Cor.g, batida = Cor.b;
float3 chao = normalize(NormalM);
float4 medio = Texture2DSample(Ruido, RuidoSampler, float2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8) * 0.067);
float4 grande = Texture2DSample(Ruido, RuidoSampler, p.yx * 0.0125 + 0.37);
float tombo = 1.0 - chao.z + (medio.b - 0.5) * 0.16 + (grande.b - 0.5) * 0.14;
float altura = medio.b * 0.6 + grande.b * 0.4;

// Chao solto: foto de grama ou terra tingida pelas cores do mapa.
float2 uvF = p * 0.42;
float3 foto = Texture2DSample(FotoSolta, FotoSoltaSampler, uvF).rgb * 4.0;
foto = lerp(dot(foto, float3(0.3, 0.59, 0.11)).xxx, foto, 0.55);
float3 relevo = Texture2DSample(RelevoSolta, RelevoSoltaSampler, uvF).rgb;
float3 solta = lerp(SoltaA.rgb, SoltaB.rgb, saturate(altura + (grande.b - 0.5) * 0.9 * (1.0 - Neve)));
solta *= lerp(float3(0.92, 0.96, 0.95), float3(1.22, 1.06, 0.92), smoothstep(0.44, 0.66, grande.b)) * (1.0 - Neve) + Neve;
float outro = saturate((0.5 - Alfa + (medio.b - 0.5) * 0.7 + (grande.b - 0.5) * 0.5) * 3.5 + 0.5) * step(0.004, 1.0 - Alfa);
float faixa = sin(w3.y * 1.55 + (grande.b - 0.5) * 5.0) * 0.5 + sin(w3.y * 3.9 + 1.0 + (medio.b - 0.5) * 3.0) * 0.3;
float3 segunda = lerp(SegundaA.rgb, SegundaB.rgb, saturate(altura + (medio.b - 0.5) * 0.9)) * (1.0 + Camadas * faixa * 0.55);
float3 cor = lerp(solta, segunda, outro) * lerp(foto, float3(1, 1, 1), Neve);
#if !ESTRADA
// Encosta: a grama rala mostra a terra, e no paredao sobra a rocha.
float penha = smoothstep(0.17, 0.33, tombo);
if (penha > 0.01)
{
    float2 lado = abs(chao.y) > abs(chao.x) ? float2(w3.z, w3.y) : float2(w3.x, w3.y);
    float3 lasca = Texture2DSampleLevel(FotoRocha, FotoRochaSampler, lado * 0.21, saturate(length(CameraRel) * 0.0004) * 5.0).rgb;
    float3 rocha = lerp(float3(0.190, 0.182, 0.172), SegundaA.rgb, 0.25 + 0.75 * Camadas) * (1.0 + (0.30 + 0.25 * Camadas) * faixa) * (0.42 + 1.15 * lasca.b);
    cor = lerp(cor, rocha, penha * lerp(1.0, 0.92, Neve));
}
#endif
float2 nxy = (medio.xy - 0.5) * 1.3 + (grande.xy - 0.5) * 0.7 + (relevo.xy - 0.5) * 1.7 * (1.0 - Neve);
float aspero = lerp(0.92, 0.62, Neve), pista = 0.0, mancha = 0.0;

#if ESTRADA
float4 sulco = Texture2DSample(Ruido, RuidoSampler, float2(Uv.x * 0.42, Uv.y * 0.034));
// A beirada quebra em lascas em vez de um degrade liso.
float orla = batida * (1.0 - batida) * 4.0;
pista = saturate((batida - 0.5 + orla * (medio.b - 0.5)) * (1.0 + Asfalto * 6.0 + orla) + 0.5);
float3 fotoP = Texture2DSample(FotoPista, FotoPistaSampler, uvF).rgb * 4.0;
float3 relevoP = Texture2DSample(RelevoPista, RelevoPistaSampler, uvF).rgb;
float trilha = lerp(saturate(sulco.b * 1.25), medio.b, Asfalto);
float3 corP = lerp(PistaA.rgb, PistaB.rgb, trilha) * lerp(fotoP, float3(1, 1, 1), NevePista);
// Marca das rodas: mais escura na terra, mais lisa no asfalto.
float roda = 1.0 - smoothstep(0.25, 0.95, abs(abs(abs(Uv.x) - 2.7) - 0.8));
corP *= 1.0 - roda * lerp(0.16, 0.10, Asfalto);
#if PINTADA
{
    float2 f = fwidth(Uv) + 0.004;
    float eixo = saturate((0.09 - abs(Uv.x)) / f.x + 0.5) * saturate((0.22 - abs(frac(Uv.y / 9.0) - 0.5)) * 9.0 / f.y + 0.5);
    float borda = saturate((0.08 - abs(abs(Uv.x) - 5.35)) / f.x + 0.5);
    // Rodovia: duas linhas amarelas no meio e brancas tracejadas entre as faixas de cada mao.
    eixo = lerp(eixo, saturate((0.045 - abs(abs(Uv.x) - 0.12)) / f.x + 0.5), Rodovia);
    borda = max(borda, Rodovia * saturate((0.05 - abs(abs(Uv.x) - 2.72)) / f.x + 0.5) * saturate((0.17 - abs(frac(Uv.y / 12.0) - 0.5)) * 12.0 / f.y + 0.5));
    float tinta = max(eixo, borda) * Asfalto * pista * smoothstep(0.25, 0.5, medio.b + 0.18);
    corP = lerp(corP, lerp(float3(0.62, 0.60, 0.56), float3(0.72, 0.50, 0.08), eixo), tinta * 0.85);
}
#endif
mancha = saturate((gelo - 0.5 + (sulco.b - 0.5) * 0.9) * 4.0 + 0.5) * step(0.02, gelo);
float3 corM = lerp(ManchaA.rgb, ManchaB.rgb, medio.b);
corM = lerp(corM, lerp(corP * 0.5, corM * 0.55, 0.45), Asfalto);
corP = lerp(corP, corM, mancha * (1.0 - 0.35 * Asfalto));
cor = lerp(cor, corP, max(pista, mancha));
float2 nP = float2((sulco.x - 0.5) * 1.6 * (1.0 - Asfalto), (sulco.y - 0.5) * 0.25) + (relevoP.xy - 0.5) * 1.5 * (1.0 - NevePista);
nxy = lerp(lerp(nxy, nP, pista), (medio.xy - 0.5) * 0.4, mancha);
aspero = lerp(aspero, lerp(lerp(0.88, 0.80, Asfalto), 0.50, NevePista) - roda * 0.06, pista);
aspero = lerp(aspero, lerp(0.42, 0.10, Gelo), mancha); // lama umida ou gelo
#endif

// Chuva: molha tudo, escurece o que e poroso e junta agua nas baixadas.
float firme = 1.0 - lerp(Neve, NevePista, pista);
float umido = max(Umido, saturate(Pocas * 1.6)) * firme;
cor *= 1.0 - umido * lerp(0.42, 0.34, pista * Asfalto);
aspero = lerp(aspero, lerp(0.62, 0.30, pista), umido * (1.0 - mancha * Gelo));
float fundo = 1.0 - saturate(medio.b * 0.55 + grande.b * 0.45);
#if ESTRADA
fundo += (1.0 - smoothstep(0.1, 0.9, abs(abs(Uv.x) - 2.7))) * 0.10 * pista; // as trilhas das rodas seguram agua
#endif
float poca = smoothstep(0.66 - 0.20 * Pocas, 0.72 - 0.20 * Pocas, fundo) * smoothstep(0.02, 0.25, Pocas) * smoothstep(0.955, 0.985, chao.z) * firme * lerp(0.55, 1.0, pista);
poca = max(poca, mancha * (1.0 - Gelo) * smoothstep(0.1, 0.6, Pocas) * 0.9);
cor = lerp(cor, cor * 0.45 + PistaA.rgb * 0.05 * (1.0 - Asfalto), poca);
aspero = lerp(aspero, 0.05, poca);
nxy *= (1.0 - 0.94 * poca) * (1.0 - 0.45 * umido);
// Argolas dos pingos, so perto.
float dist = length(CameraRel) * 0.01;
if (Chuva > 0.05 && poca > 0.05 && dist < 24.0)
{
    float2 g = p * 3.2, c = floor(g), q = g - c - 0.5;
    float s = R.Sorte(c + 3.0), t = frac(Tempo * 1.4 + s);
    q -= (float2(s, frac(s * 7.7)) - 0.5) * 0.5;
    float d = length(q) + 1e-3;
    nxy += q / d * sin((d - t * 0.5) * 44.0) * exp(-abs(d - t * 0.5) * 16.0) * (1.0 - t) * 0.35 * Chuva * poca * saturate(1.6 - dist / 15.0);
}
// T e B do plano do chao nos eixos da Unreal: x do nucleo = Y, z do nucleo = X.
NormalS = normalize(chao + float3(nxy.y, nxy.x, 0.0) * 0.55);
Aspero = clamp(aspero, 0.04, 1.0);
Metalico = 0.0;
Oclusao = ao;
Luz = 0.0;
return max(cor, 0.0);
)HLSL");

void BuildGround(const TCHAR* Name, bool bRoad, bool bPainted)
{
	FBuilder B(Name);
	auto* Rel = B.Node<UMaterialExpressionWorldPosition>();
	Rel->WorldPositionShaderOffset = WPT_CameraRelative;
	TArray<FPin> Pins = Join({{B.World(), {TEXT("CameraRel"), Rel, 0}, B.Normal(), B.Uv(TEXT("Uv"), 0), B.Time()}, B.Color(),
		{B.Vector(TEXT("SoltaA"), FLinearColor(0.10f, 0.13f, 0.04f)), B.Vector(TEXT("SoltaB"), FLinearColor(0.20f, 0.24f, 0.08f)),
		 B.Vector(TEXT("SegundaA"), FLinearColor(0.30f, 0.20f, 0.12f)), B.Vector(TEXT("SegundaB"), FLinearColor(0.44f, 0.30f, 0.20f)),
		 B.Vector(TEXT("PistaA"), FLinearColor(0.18f, 0.11f, 0.06f)),
		 B.Scalar(TEXT("Neve"), 0.f), B.Scalar(TEXT("NevePista"), 0.f), B.Scalar(TEXT("Camadas"), 0.f), B.Scalar(TEXT("Asfalto"), 0.f), B.Scalar(TEXT("Gelo"), 0.f),
		 B.Texture(TEXT("Ruido"), TEXT("Neve")), B.Texture(TEXT("FotoSolta"), TEXT("GramaCor")), B.Texture(TEXT("RelevoSolta"), TEXT("GramaRelevo")),
		 B.Global(TEXT("Chuva")), B.Global(TEXT("Umido")), B.Global(TEXT("Pocas"))}});
	// "Neve" aqui e a do mapa (1 = chao de neve), nao a do clima.
	TArray<FString> Defines;
	if (bRoad)
	{
		Pins.Append({B.Vector(TEXT("PistaB"), FLinearColor(0.32f, 0.20f, 0.12f)), B.Vector(TEXT("ManchaA"), FLinearColor(0.08f, 0.05f, 0.03f)), B.Vector(TEXT("ManchaB"), FLinearColor(0.16f, 0.10f, 0.06f)),
			B.Texture(TEXT("FotoPista"), TEXT("TerraCor")), B.Texture(TEXT("RelevoPista"), TEXT("TerraRelevo"))});
		Defines.Add(TEXT("ESTRADA"));
		if (bPainted)
		{
			Defines.Add(TEXT("PINTADA"));
			Pins.Add(B.Scalar(TEXT("Rodovia"), 0.f));
		}
	}
	else Pins.Add(B.Texture(TEXT("FotoRocha"), TEXT("Rocha")));
	B.Code(FString(Common) + GroundCode, CMOT_Float3, MP_BaseColor, {Rough, Metal, NormalOut, Occlusion, Glow}, Pins, Defines);
	B.Finish(false);
}

// ------------------------------------------------------------ plantas
void BuildPlant(const TCHAR* Name, const TCHAR* Photo, float Grey, float Through)
{
	FBuilder B(Name);
	B.Material->BlendMode = BLEND_Masked;
	B.Material->TwoSided = true;
	B.Material->OpacityMaskClipValue = 0.4f;
	B.Material->SetShadingModel(MSM_TwoSidedFoliage);
	B.Code(TEXT(R"HLSL(
float4 t = Texture2DSample(Folha, FolhaSampler, Uv);
float3 N = normalize(NormalM);
Recorte = t.a;
NormalS = N;
// A foto traz claro e escuro; a cor e a do vertice.
float3 cor = lerp(t.rgb, 0.1 + 2.0 * t.rgb, Cinza) * pow(max(Cor, 0.0001), 2.2);
// Cobertura em cima: neve nas arvores do mapa gelado.
float topo = smoothstep(0.42, 0.58, abs(N.z) + (t.g - 0.4) * 0.5) * Cobertura;
cor = lerp(cor, CorTopo.rgb * 0.85, topo) * (1.0 - 0.22 * Umido * (1.0 - topo));
Aspero = lerp(0.80, 0.55, Umido); Metalico = 0.0; Oclusao = Alfa; Luz = 0.0;
Atravessa = cor * float3(1.25, 1.2, 0.5) * Luz_dentro * (1.0 - topo);
return max(cor, 0.0);
)HLSL"), CMOT_Float3, MP_BaseColor, {Rough, Metal, NormalOut, Occlusion, Glow, Mask, {TEXT("Atravessa"), CMOT_Float3, MP_SubsurfaceColor}},
		Join({{B.Uv(TEXT("Uv"), 0), B.Normal(), B.Texture(TEXT("Folha"), Photo), B.Scalar(TEXT("Cinza"), Grey), B.Scalar(TEXT("Luz_dentro"), Through), B.Scalar(TEXT("Cobertura"), 0.f), B.Vector(TEXT("CorTopo"), FLinearColor(0.88f, 0.90f, 0.94f)), B.Global(TEXT("Umido"))}, B.Color()}));
	// Vento: o tronco verga devagar e a ponta dos ramos treme. uv1.x = quanto cada ponto balanca.
	B.Code(TEXT(R"HLSL(
float3 w = Mundo.yzx * 0.01; float h = max(Local.z * 0.01, 0.0), peso = min(Peca.x, 0.5);
float fase = (floor(w.x / 3.0) + floor(w.z / 3.0)) * 0.39, rajada = 0.65 + 0.35 * sin(Tempo * 0.37 + fase * 0.4);
float verga = sin(Tempo * 0.9 + fase) * 0.7 + sin(Tempo * 1.63 + fase * 1.7) * 0.3;
float2 treme = float2(sin(Tempo * 2.3 + w.x * 1.9 + w.y), sin(Tempo * 2.9 + w.z * 2.1 + w.y * 1.3));
float2 d = (float2(0.8, 0.6) * verga * (h * h * 0.0009 + peso * 0.07) + treme * peso * 0.085) * rajada * Vento * Balanco;
return float3(d.y, d.x, 0.0) * 100.0;
)HLSL"), CMOT_Float3, MP_WorldPositionOffset, {}, {B.World(), {TEXT("Local"), B.Node<UMaterialExpressionPreSkinnedPosition>(), 0}, B.Uv(TEXT("Peca"), 1), B.Time(), B.Scalar(TEXT("Balanco"), 1.f), B.Global(TEXT("Vento"))});
	B.Finish(true);
}

// ------------------------------------------------------------ rocha, objetos, montanha
// Objetos: uv0.x = -2 brilha sempre, -3 so a noite; uv0.y = forca do brilho.
void BuildObject(const TCHAR* Name, bool bStone, bool bFar, bool bBreaks)
{
	FBuilder B(Name);
	TArray<FString> Defines;
	if (bStone) Defines.Add(TEXT("PEDRA"));
	if (bFar) Defines.Add(TEXT("LONGE"));
	TArray<FPin> Pins = Join({{B.World(), B.Normal(), B.Uv(TEXT("Uv"), 0), B.Vector(TEXT("CorTopo"), FLinearColor(0.88f, 0.90f, 0.94f)), B.Vector(TEXT("Tinta"), FLinearColor(1.f, 1.f, 1.f)),
		B.Scalar(TEXT("Cobertura"), 0.f), B.Scalar(TEXT("Brilho"), 1.f), B.Global(TEXT("Umido")), B.Global(TEXT("Noite"))}, B.Color()});
	if (bStone) Pins.Add(B.Texture(TEXT("FotoRocha"), TEXT("Rocha")));
	B.Code(TEXT(R"HLSL(
float3 w = Mundo.yzx * 0.01, N = normalize(NormalM), n = N.yzx;
float altura = 0.5;
#if PEDRA
#if LONGE
float escala = 0.016;
#else
float escala = 0.21;
#endif
// Projecao no eixo que mais manda: uma leitura em vez de tres.
float3 a = abs(n); a.y *= 0.8;
float2 q = a.y > max(a.x, a.z) ? w.xz : a.x > a.z ? w.zy : w.xy;
float3 r = Texture2DSampleGrad(FotoRocha, FotoRochaSampler, q * escala, ddx(w.xz + w.yy) * escala, ddy(w.xz + w.yy) * escala).rgb;
altura = r.b;
N = normalize(N + float3(r.y - 0.5, r.x - 0.5, 0.0) * 1.1);
#endif
float3 Tom = pow(max(Cor, 0.0001), 2.2);
float3 cor = Tom * Tinta.rgb * (0.65 + 0.7 * altura);
float corte = 0.42, subida = 0.0;
#if LONGE
corte = 0.66; subida = 1.3 * saturate(1.0 - Uv.x);
#endif
float topo = smoothstep(corte, corte + 0.16, N.z + (altura - 0.5) * 0.6 - subida) * Cobertura;
cor = lerp(cor, CorTopo.rgb * (0.74 + 0.16 * altura), topo) * (1.0 - 0.22 * Umido * (1.0 - topo));
float proprio = step(Uv.x, -1.5) * step(0.0, Uv.y);
Luz = proprio * Tom * max(Uv.y, 0.0) * lerp(1.0, Noite, step(Uv.x, -2.5)) * Brilho;
NormalS = N; Metalico = 0.0; Oclusao = Alfa;
Aspero = lerp(lerp(0.78, 0.48, Umido), 0.75, topo);
return max(cor, 0.0);
)HLSL"), CMOT_Float3, MP_BaseColor, {Rough, Metal, NormalOut, Occlusion, Glow}, Pins, Defines);
	if (bBreaks) AddBroken(B);
	B.Finish(true);
}

// ------------------------------------------------------------ predios
// uv0: parede = (janela, andar) com uma unidade por celula de 2,6 x 3,2 m; x < -0,5 = outra peca; -2 e -3 = luz propria.
void BuildBuilding()
{
	FBuilder B(TEXT("M_Predio"));
	B.Code(FString(Common) + TEXT(R"HLSL(
float3 w3 = Mundo.yzx * 0.01, N = normalize(NormalM), Tom = pow(max(Cor, 0.0001), 2.2), cor = Tom;
float2 celula = floor(Uv), f = Uv - celula, w = fwidth(Uv) + 0.001;
float proprio = step(Uv.x, -1.5), parede = step(-0.5, Uv.x), terreo = step(Uv.y, 1.0) * parede;
float2 q = abs(N.z) > 0.7 ? w3.xz : float2(w3.x + w3.z, w3.y);
float3 muro = Texture2DSample(Parede, ParedeSampler, q * 0.19).rgb;
NormalS = N; Metalico = 0.0; Luz = 0.0; Aspero = 0.85; Oclusao = Alfa;
if (parede > 0.5)
{
    // Cada predio tem o seu jeito de janela: recortada, em fita ou alta. Quem decide e a cor dele.
    float jeito = frac(dot(floor(Cor * 255.0 + 0.5), float3(0.137, 0.291, 0.419))), fita = step(0.72, jeito), alta = step(jeito, 0.34);
    float s1 = R.Sorte(celula + 3.0), s2 = R.Sorte(celula + 11.0), perto = saturate(1.6 - max(w.x, w.y) * 2.2);
    float2 meio = lerp(lerp(float2(0.5, 0.54), float2(0.5, 0.50), alta), float2(0.5, 0.56), fita), metade = lerp(lerp(float2(0.27, 0.25), float2(0.20, 0.36), alta), float2(0.52, 0.24), fita);
    meio = lerp(meio, float2(0.5, 0.42), terreo); metade = lerp(metade, float2(0.455, 0.33), terreo);
    float vao = lerp(0.30, R.Caixa(f, meio, metade, w), perto);
    float gasto = saturate(1.0 - Uv.y * 1.3);
    cor *= (0.80 + 0.30 * R.Mancha(q * 0.35)) * lerp(1.0, muro.b * 2.0, 0.75) * lerp(1.0, 0.80, gasto);
    float moldura = (1.0 - fita) * (1.0 - terreo) * perto * R.Caixa(f, meio, metade + float2(0.045, 0.034), w);
    cor = lerp(cor, float3(0.50, 0.48, 0.44), moldura * 0.8);
    float faixa = R.Caixa(float2(0.5, f.y), float2(0.5, 0.965), float2(0.6, 0.035), w) * perto;
    cor *= 1.0 + 0.22 * faixa;
    NormalS = normalize(N + float3(-N.y, N.x, 0.0) * (muro.x - 0.5) * 0.8 + float3(0, 0, 1) * (muro.y - 0.5) * 0.8);
    // Porta de aco fechada em algumas lojas.
    float fechada = terreo * step(s1, 0.24);
    float3 aco = float3(0.30, 0.31, 0.32) * (0.75 + 0.25 * sin(f.y * 90.0) * perto);
    // Comodo visto pelo vidro: parede do fundo mais clara em cima, cortina em algumas janelas.
    float2 g = (f - meio) / metade;
    float3 dentro = lerp(float3(0.05, 0.045, 0.04), float3(0.12, 0.11, 0.10), saturate(g.y * 0.5 + 0.5)) + 0.10 * step(0.6, s2) * step(0.55, abs(g.x));
    cor = lerp(cor, lerp(dentro * 0.5, aco, fechada), vao);
    Aspero = lerp(0.85, lerp(0.08, 0.45, fechada), vao);
    NormalS = normalize(lerp(NormalS, N, vao));
    // A noite: um comodo em cada tres aceso e as lojas abertas iluminando a calcada.
    float acesa = lerp(step(0.66, s2), 1.0, terreo) * (1.0 - fechada);
    float3 lampada = lerp(float3(1.0, 0.72, 0.40), float3(0.80, 0.90, 1.0), step(0.75, s1)) * (0.5 + 0.7 * s1);
    Luz = lampada * acesa * vao * (0.75 + 0.25 * g.y) * Noite * lerp(1.1, 1.8, terreo) * Brilho;
    float letreiro = terreo * R.Caixa(f, float2(0.5, 0.845), float2(0.47, 0.065), w) * perto * (1.0 - fechada);
    float3 neon = saturate(abs(frac(s1 + float3(0.0, 0.33, 0.67)) * 6.0 - 3.0) - 1.0);
    cor = lerp(cor, neon * 0.5, letreiro);
    Luz += neon * letreiro * (0.15 + 1.6 * Noite) * Brilho;
}
else
{
    cor *= lerp(1.0, muro.b * 2.0, 0.6);
    // Telha: fileiras onduladas que descem o telhado.
    if (Uv.y < -2.5) cor *= 0.72 + 0.28 * abs(sin((abs(N.x) > abs(N.y) ? w3.x : w3.z) * 15.0)) * saturate(1.6 - length(fwidth(w3.xz)) * 9.0);
    Luz = proprio * Tom * clamp(Uv.y, 0.0, 8.0) * lerp(1.0, Noite, step(Uv.x, -2.5)) * Brilho;
}
float deitado = saturate(N.z * 4.0 - 3.0);
float poca = Umido * deitado * smoothstep(0.45, 0.62, R.Mancha(w3.xz * 0.45));
cor *= 1.0 - 0.28 * Umido;
Aspero = lerp(min(Aspero, lerp(0.85, 0.50, Umido)), 0.08, poca);
return max(cor, 0.0);
)HLSL"), CMOT_Float3, MP_BaseColor, {Rough, Metal, NormalOut, Occlusion, Glow},
		Join({{B.World(), B.Normal(), B.Uv(TEXT("Uv"), 0), B.Texture(TEXT("Parede"), TEXT("Parede")), B.Scalar(TEXT("Brilho"), 1.f), B.Global(TEXT("Umido")), B.Global(TEXT("Noite"))}, B.Color()}));
	AddBroken(B);
	B.Finish(false);
}

// ------------------------------------------------------------ agua e gelo
// Vertice: R = perto da margem (1).
void BuildWater()
{
	FBuilder B(TEXT("M_Agua"));
	B.Code(TEXT(R"HLSL(
float2 p = Mundo.yx * 0.01;
float3 N = normalize(NormalM);
float4 a = Texture2DSample(Ruido, RuidoSampler, p * 0.045 + Tempo * float2(0.011, 0.007) * (1.0 - Gelo));
float4 b = Texture2DSample(Ruido, RuidoSampler, p.yx * 0.12 - Tempo * float2(0.013, 0.019) * (1.0 - Gelo));
float2 onda = ((a.xy - 0.5) * 0.5 + (b.xy - 0.5) * 0.35) * lerp(0.25 + 0.20 * Vento, 0.12, Gelo);
NormalS = normalize(N + float3(onda.y, onda.x, 0.0));
float raso = smoothstep(0.1, 1.0, Cor.r);
float3 agua = lerp(Funda.rgb, Rasa.rgb, raso);
float espuma = (1.0 - Gelo) * smoothstep(0.72, 0.98, Cor.r + (a.b - 0.5) * 0.5 + 0.06 * sin(Tempo * 0.9 + p.y * 0.05)) * step(0.45, b.b);
float trinca = Gelo * smoothstep(0.46, 0.50, b.b) * smoothstep(0.56, 0.52, b.b);
float3 cor = lerp(agua, float3(0.78, 0.80, 0.80), espuma * 0.7 + trinca * 0.3);
Aspero = lerp(lerp(0.06, 0.14, Gelo) + 0.12 * Chuva, 0.7, espuma);
Metalico = 0.0; Oclusao = 1.0; Luz = 0.0;
return cor;
)HLSL"), CMOT_Float3, MP_BaseColor, {Rough, Metal, NormalOut, Occlusion, Glow},
		Join({{B.World(), B.Normal(), B.Time(), B.Texture(TEXT("Ruido"), TEXT("Neve")), B.Scalar(TEXT("Gelo"), 0.f), B.Vector(TEXT("Funda"), FLinearColor(0.008f, 0.035f, 0.045f)),
			B.Vector(TEXT("Rasa"), FLinearColor(0.05f, 0.14f, 0.13f)), B.Global(TEXT("Vento")), B.Global(TEXT("Chuva"))}, B.Color()}));
	B.Finish(false);
}

// ------------------------------------------------------------ ceu
// Fotos do Poly Haven gravadas como raiz de c / (1 + c), so do horizonte para cima.
void BuildSky()
{
	FBuilder B(TEXT("M_Ceu"));
	B.Material->SetShadingModel(MSM_Unlit);
	B.Material->TwoSided = true;
	B.Material->bIsSky = true;
	TArray<FPin> Pins = B.Local(true);
	Pins.Append({B.Time(), B.Texture(TEXT("FotoA"), TEXT("Ceu_dia")), B.Texture(TEXT("FotoB"), TEXT("Ceu_dia")), B.Scalar(TEXT("Mistura"), 1.f), B.Vector(TEXT("Tinta"), FLinearColor(1.f, 1.f, 1.f, 0.f)),
		B.Vector(TEXT("Disco"), FLinearColor(0.f, 0.f, 1.f, 1.f)), B.Vector(TEXT("Nevoa"), FLinearColor(0.4f, 0.45f, 0.55f, 0.f)), B.Scalar(TEXT("Clarao"), 0.f)});
	B.Code(FString(Common) + TEXT(R"HLSL(
float3 u = normalize(Local), d = u.yzx;
float perto = dot(u, Disco.xyz);
float2 uv = float2(atan2(d.x, d.z) * 0.15915494 + 0.5, 1.0 - asin(saturate(d.y)) * 0.63661977);
uv.x += 0.014 * sin(Tempo * 0.0105) * saturate((1.0 - perto) * 2.5) * saturate(d.y * 9.0);
float3 c = Texture2DSampleLevel(FotoB, FotoBSampler, uv, 0).rgb;
if (Mistura < 1.0) c = lerp(Texture2DSampleLevel(FotoA, FotoASampler, uv, 0).rgb, c, Mistura);
c *= c;
float3 cor = c / max(1.0 - c, 0.02) * Tinta.rgb;
float lua = smoothstep(0.99970, 0.99977, perto);
float3 noite = float3(1.5, 1.6, 1.75) * lua + float3(0.05, 0.07, 0.11) * pow(saturate(perto), 220.0);
if (Tinta.a > 0.01)
{
    float2 p = d.xz / (1.0 + max(d.y, 0.0)) * 118.0, casa = floor(p), q = p - casa - 0.5;
    float a = R.Sorte(casa + 17.0), b = R.Sorte(casa + 71.0), forca = saturate(frac(a * 57.31 + b * 91.7) * 8.0 - 7.0);
    q -= (float2(a, b) - 0.5) * 0.7;
    cor += lerp(float3(1.0, 0.82, 0.62), float3(0.72, 0.85, 1.0), a) * (0.10 + 2.6 * forca * forca * forca) * step(0.001, forca) * smoothstep(0.15, 0.03, length(q)) * smoothstep(0.02, 0.2, d.y)
        * Tinta.a * Disco.a * saturate(1.0 - dot(cor, float3(4.0, 4.0, 4.0))) * (1.0 - lua);
}
float3 disco = float3(40.0, 31.0, 20.0) * smoothstep(0.99986, 0.99993, perto) + float3(0.9, 0.62, 0.34) * pow(saturate(perto), 1400.0);
cor += lerp(disco * Tinta.g, noite, Tinta.a) * Disco.a;
// O pe do ceu some na mesma cor da neblina.
cor = lerp(cor, Nevoa.rgb, saturate(Nevoa.a * exp2(-max(d.y, 0.0) * 9.0) + step(d.y, 0.0)));
cor += float3(0.75, 0.85, 1.1) * Clarao * (0.35 + 0.65 * R.Mancha(d.xz * 3.0));
return min(cor, 60.0);
)HLSL"), CMOT_Float3, MP_EmissiveColor, {}, Pins);
	B.Finish(false);
}

// ------------------------------------------------------------ particulas
// Dados por instancia: 0 a 2 cor, 3 opacidade, 4 desenho (0 nuvem, 1 risco de chuva, 2 argola, 3 floco, 4 fogo ou faisca).
void BuildParticle()
{
	FBuilder B(TEXT("M_Particula"));
	B.Material->SetShadingModel(MSM_Unlit);
	B.Material->BlendMode = BLEND_AlphaComposite;
	B.Material->TwoSided = true;
	B.Material->bDisableDepthTest = false;
	B.Code(TEXT(R"HLSL(
float2 c = Uv * 2.0 - 1.0; float r = length(c), a;
if (Tipo < 0.5) a = Texture2DSample(Nuvem, NuvemSampler, Uv).a;
else if (Tipo < 1.5) a = saturate(1.0 - abs(c.x)) * (1.0 - c.y * c.y);
else if (Tipo < 2.5) { float b = saturate(1.0 - abs(r - 0.78) / 0.16); a = b * b + 0.10 * step(r, 0.78); }
else if (Tipo < 3.5) a = smoothstep(1.0, 0.35, r);
else a = pow(saturate(1.0 - r), 1.5);
a = saturate(a * Forca);
float fogo = step(3.5, Tipo);
Opaco = a * (1.0 - fogo);
return float3(Vermelho, Verde, Azul) * a * lerp(LuzAmbiente.rgb, float3(1, 1, 1), fogo);
)HLSL"), CMOT_Float3, MP_EmissiveColor, {{TEXT("Opaco"), CMOT_Float1, MP_Opacity}},
		{B.Uv(TEXT("Uv"), 0), B.Texture(TEXT("Nuvem"), TEXT("Nuvem")), B.Instance(TEXT("Vermelho"), 0), B.Instance(TEXT("Verde"), 1), B.Instance(TEXT("Azul"), 2), B.Instance(TEXT("Forca"), 3), B.Instance(TEXT("Tipo"), 4), B.Global(TEXT("LuzAmbiente"))});
	B.Finish(true);
}

/** Marca de pneu: um retangulo deitado por trecho. Dados: 0 a 2 cor, 3 forca. */
void BuildTrack()
{
	FBuilder B(TEXT("M_Rastro"));
	B.Material->BlendMode = BLEND_Translucent;
	B.Material->TranslucencyLightingMode = TLM_SurfacePerPixelLighting;
	B.Code(TEXT(R"HLSL(
float x = abs(Uv.x * 2.0 - 1.0);
float banda = smoothstep(1.0, 0.72, x) * (0.72 + 0.28 * step(0.25, frac(x * 2.5)));
Opaco = saturate(banda * Forca); Aspero = lerp(0.85, 0.35, Umido); NormalS = normalize(NormalM);
return float3(Vermelho, Verde, Azul);
)HLSL"), CMOT_Float3, MP_BaseColor, {{TEXT("Opaco"), CMOT_Float1, MP_Opacity}, Rough, NormalOut},
		{B.Uv(TEXT("Uv"), 0), B.Normal(), B.Instance(TEXT("Vermelho"), 0), B.Instance(TEXT("Verde"), 1), B.Instance(TEXT("Azul"), 2), B.Instance(TEXT("Forca"), 3), B.Global(TEXT("Umido"))});
	B.Finish(true);
}
}

void RallyMaterials::BuildAll()
{
	BuildGlobals();
	BuildCar();
	BuildCabin();
	BuildGlass();
	BuildGround(TEXT("M_Chao"), false, false);
	BuildGround(TEXT("M_Estrada"), true, true);
	BuildPlant(TEXT("M_Planta_Galho"), TEXT("Galho"), 1.f, 0.45f);
	BuildPlant(TEXT("M_Planta_Folhas"), TEXT("Folhas"), 1.f, 0.55f);
	BuildPlant(TEXT("M_Planta_Capim"), TEXT("Capim"), 1.f, 0.70f);
	BuildPlant(TEXT("M_Planta_Cartao"), TEXT("ArvoresAoLonge"), 0.f, 0.35f);
	BuildObject(TEXT("M_Rocha"), true, false, false);
	BuildObject(TEXT("M_Objeto"), false, false, true);
	BuildObject(TEXT("M_Montanha"), true, true, false);
	BuildBuilding();
	BuildWater();
	BuildSky();
	BuildParticle();
	BuildTrack();
}
