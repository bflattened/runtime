// Licensed to the .NET Foundation under one or more agreements.
// The .NET Foundation licenses this file to you under the MIT license.

using Internal.Reflection;
using Internal.Reflection.Core.Execution;

namespace Internal.Runtime.CompilerHelpers
{
    public class LibraryInitializer
    {
        public static void InitializeLibrary()
        {
            ReflectionCoreExecution.InitializeDisabledReflection(static typeHandle => new RuntimeAssemblyInfo(typeHandle));
        }
    }
}
