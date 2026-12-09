import os,re
kts=os.path.exists('android/app/build.gradle.kts')
p='android/app/build.gradle.kts' if kts else 'android/app/build.gradle'
s=open(p).read()
if 'coreLibraryDesugaring' not in s:
    flag='isCoreLibraryDesugaringEnabled = true' if kts else 'coreLibraryDesugaringEnabled true'
    s=re.sub(r'(compileOptions\s*\{)',r'\1\n        '+flag,s,count=1)
    dep='coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")' if kts else "coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'"
    s+='\n\ndependencies {\n    '+dep+'\n}\n'
    open(p,'w').write(s)
print(open(p).read())
