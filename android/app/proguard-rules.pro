# ---------- 基本配置(基本不会改动) ----------
# 代码混淆压缩比，0~7，默认5
-optimizationpasses 5
# 混淆时不使用大小写混合，混淆后的类名为小写
-dontusemixedcaseclassnames
# 指定不去忽略非公共库的类
-dontskipnonpubliclibraryclasses
# 指定不忽略包可见的库类成员(字段和方法)，默认解析时会跳过这些类成员
-dontskipnonpubliclibraryclassmembers
# 去掉ProGuard预校验步骤（Android不需要），可加快混淆速度
-dontpreverify
# 包含verbose，混淆后会生成映射文件，printmapping指定混淆文件名，文件中包含类名与混淆后类名映射关系，可作为解混淆参考
-verbose
-printmapping proguardMapping.txt
# 混淆算法，参数为过滤器，谷歌推荐，无需修改
-optimizations !code/simplification/cast,!field/*,!class/merging/*

# Annotation不混淆，InnerClasses视情况添加
-keepattributes *Annotation*,InnerClasses
# 泛型不混淆
-keepattributes Signature
# 抛出异常时，保留代码行号
-keepattributes SourceFile,LineNumberTable

# ---------- 默认不混淆类 ----------
# 保留本地native方法不被混淆
-keepclasseswithmembernames class * {
    native <methods>;
}

# 保留继承自Activity、Application等的子类
-keep public class * extends android.app.Activity
-keep public class * extends android.app.Application
-keep public class * extends android.app.Service
-keep public class * extends android.content.BroadcastReceiver
-keep public class * extends android.content.ContentProvider
-keep public class * extends android.app.backup.BackupAgentHelper
-keep public class * extends android.preference.Preference
-keep public class * extends android.view.View
-keep class android.support.** {*;}

# 保留Activity中参数是View的方法，避免layout中onClick指定方法无法调用
-keepclassmembers class * extends android.app.Activity{
    public void *(android.view.View);
}

# 确保枚举类不被混淆
-keepclassmembers enum * {
    public static **[] values();
    public static ** valueOf(java.lang.String);
}

# 确保自定义View不被混淆
-keep public class * extends android.view.View{
    *** get*();
    void set*(***);
    public <init>(android.content.Context);
    public <init>(android.content.Context, android.util.AttributeSet);
    public <init>(android.content.Context, android.util.AttributeSet, int);
}

# 确保序列化类不被混淆
-keep class * implements android.os.Parcelable {
    public static final android.os.Parcelable$Creator *;
}
-keepclassmembers class * implements java.io.Serializable {
    static final long serialVersionUID;
    private static final java.io.ObjectStreamField[] serialPersistentFields;
    private void writeObject(java.io.ObjectOutputStream);
    private void readObject(java.io.ObjectInputStream);
    java.lang.Object writeReplace();
    java.lang.Object readResolve();
}

# 确保R(资源)的所有类及其方法不被混淆
-keep class **.R$* {
    *;
}

# 确保带有回调函数onXxxEvent的不被混淆
-keepclassmembers class * {
    void *(**On*Event);
}

# WebView混淆
-keepclassmembers class fqcn.of.javascript.interface.for.Webview {
    public *;
}
-keepclassmembers class * extends android.webkit.WebViewClient {
    public void *(android.webkit.WebView, java.lang.String, android.graphics.Bitmap);
    public boolean *(android.webkit.WebView, java.lang.String);
}
-keepclassmembers class * extends android.webkit.WebViewClient {
    public void *(android.webkit.WebView, jav.lang.String);
}

# ---------- 三方库混淆 ----------
# 三方库介绍文档中一般会有混淆规则，拷贝过来即可

# ---------- 定制化混淆 ----------
# 一些实体类需要与服务器进行交互及各种json交互，需保留
# 保留实体类不被混淆，确保实体类放入同一个包路径下，避免遗漏
-keep public class com.dcxing.data.** {
    public void set*(***);
    public *** get*();
    public *** is*();
}

# 保留某个包下所有类不混淆
-keep class com.dcxing.data.** {*;}

# 保留某个类不混淆
-keep public class com.dcxing.Test {*;}

# 保留某个类的内部类不混淆
-keep class com.dcxing.Test$* {*;}

# 保留某个子类不混淆
-keep public class * extends com.dcxing.AbsText {*;}

# 保留某个接口实现类不混淆
-keep class * implements com.dcxing.IText {*;}

## 保留类构造方法和特定方法不混淆
#-keepclassmembers class com.dcxing.Test {
#    public <init>();
#    public void test(java.lang:String);
#}



-dontwarn com.beizi.fusion.**
-dontwarn com.beizi.ad.**
-keep class com.beizi.fusion.** {*; }
-keep class com.beizi.ad.** {*; }

-ignorewarnings
-dontwarn com.baidu.mobads.sdk.api.**
-keepclassmembers class * extends android.app.Activity{
public void(android.view.View);
}
-keepclassmembers enum *{
public static []values();
public static valueOf(java.lang.String);
}
-keep class com.baidu.mobads.**{*;}
-keep class com.style.widget.**{*;}
-keep class com.component.**{*;}
-keep class com.baidu.ad.magic.flute.**{*;}
-keep class com.baidu.mobstat.forbes.**{*;}


-keep class org.chromium.** {*;}
-keep class org.chromium.** { *; }
-keep class aegon.chrome.** { *; }
-keep class com.kwai.**{ *; }
-keep class com.kwad.**{ *; }
-dontwarn com.kwai.**
-dontwarn com.kwad.**
-dontwarn com.ksad.**
-dontwarn aegon.chrome.**

-keepattributes Signature
-keepattributes Annotation
-dontwarn sun.misc.**
-keep class com.google.gson.examples.android.model.**{<fields>; }
-keep class * implements com.google.gson.TypeAdapterFactory
-keep class * implements com.google.gson.JsonSerializer
-keep class * implements com.google.gson.JsonDeserializer

-keep class com.bytedance.sdk.openadsdk.** { *; }
-keep public interface com.bytedance.sdk.openadsdk.downloadnew.** {*;}
-keep class com.pgl.sys.ces.** {*;}
-keep class com.bytedance.embed_dr.** {*;}
-keep class com.bytedance.embedapplog.** {*;}

-keep class com.meishu.sdk.**{*;}
-keep class com.sxwl.ads.** {*;}

# 友盟 SDK 内部和 Flutter 插件会通过反射检查类名，release 混淆时必须保留。
-keep class com.umeng.** { *; }
-keep class com.uc.** { *; }
-dontwarn com.umeng.**
-dontwarn com.uc.**
