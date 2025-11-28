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
    disableHostCheck: true,  // Allow any hostname in development
  },
};
