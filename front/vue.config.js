module.exports = {
  transpileDependencies: [
    'vuetify',
  ],
  pages: {
    index: {
      // entry for the page
      entry: 'src/main.js',
      title: 'BounCA PKI',
    },
  },
  devServer: {
    allowedHosts: 'all',  // Allow any hostname in development (webpack 5)
  },
};
